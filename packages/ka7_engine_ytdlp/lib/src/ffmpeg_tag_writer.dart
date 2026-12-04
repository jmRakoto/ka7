import 'dart:convert';
import 'dart:io';

import 'package:ka7_core/ka7_core.dart';

import 'engine_binaries.dart' show EngineSetup, EngineStatus;
import 'ytdlp_extractor.dart' show RunProcess;

/// Writes tags with ffmpeg without re-encoding (desktop): into a copy next
/// to the file, read back by ffprobe, and only then over the original.
final class FfmpegTagWriter implements TagWriter {
  FfmpegTagWriter({
    required this.run,
    required this.ffmpeg,
    required this.ffprobe,
  });

  /// The ffmpeg [status] found, and the ffprobe next to it (both come in
  /// the same build); null without ffmpeg.
  static FfmpegTagWriter? of(EngineStatus status, {required RunProcess run}) {
    final ffmpeg = status.ffmpeg;
    if (ffmpeg == null) return null;
    final name = RegExp(r'ffmpeg(\.exe)?$');
    return FfmpegTagWriter(
      run: run,
      ffmpeg: ffmpeg,
      ffprobe: ffmpeg.replaceFirstMapped(
        name,
        (match) => 'ffprobe${match[1] ?? ''}',
      ),
    );
  }

  final RunProcess run;
  final String ffmpeg;
  final String ffprobe;

  @override
  Future<LibraryTrack> write(LibraryTrack track, TagEdit edit) async {
    if (!canEditTags(track)) {
      throw TagWriteFailure(TagWriteError.unsupportedFormat, track.format);
    }
    final file = File(track.location);
    if (!await file.exists()) {
      throw TagWriteFailure(TagWriteError.fileMissing, track.location);
    }
    final format = track.format.toLowerCase();
    final name = file.uri.pathSegments.last;
    final dot = name.lastIndexOf('.');
    // Same folder: the final rename stays on the same disk.
    final copy = File(
      '${file.parent.path}/.${dot > 0 ? name.substring(0, dot) : name}'
      '.ka7-tags.$format',
    );
    try {
      final original = await _probe(file.path);
      final made = await _run(
        ffmpeg,
        tagWriteArgs(
          input: file.path,
          output: copy.path,
          format: format,
          edit: edit,
          probed: original,
        ),
      );
      if (made.exitCode != 0) {
        throw TagWriteFailure(TagWriteError.unknown, '${made.stderr}'.trim());
      }
      final written = await _probe(copy.path);
      if (tagMismatch(
            edit,
            format: format,
            original: original,
            written: written,
          )
          case final why?) {
        throw TagWriteFailure(TagWriteError.verifyFailed, why);
      }
      await copy.rename(file.path);
    } finally {
      if (await copy.exists()) await copy.delete();
    }
    return edit.applyTo(track);
  }

  Future<ProbedFile> _probe(String path) async {
    final result = await _run(ffprobe, [
      '-v', 'error', '-show_entries', //
      'format=duration:format_tags:stream=index,codec_type'
          ':stream_disposition=attached_pic:stream_tags',
      '-of', 'json', path,
    ]);
    if (result.exitCode != 0) {
      throw TagWriteFailure(TagWriteError.unknown, '${result.stderr}'.trim());
    }
    return ProbedFile.fromJson(
      jsonDecode('${result.stdout}') as Map<String, Object?>,
    );
  }

  Future<ProcessResult> _run(String executable, List<String> arguments) async {
    try {
      return await run(executable, arguments);
    } on ProcessException catch (error) {
      throw TagWriteFailure(TagWriteError.toolMissing, error.message);
    }
  }
}

/// [FfmpegTagWriter] with the ffmpeg of the engine as it is when tags are
/// written (desktop: it may be installed after launch).
final class EngineTagWriter implements TagWriter {
  EngineTagWriter(this.setup, {required this.run});

  final EngineSetup setup;
  final RunProcess run;

  @override
  Future<LibraryTrack> write(LibraryTrack track, TagEdit edit) async {
    final writer = FfmpegTagWriter.of(await setup.check(), run: run);
    if (writer == null) {
      throw const TagWriteFailure(TagWriteError.toolMissing, 'ffmpeg');
    }
    return writer.write(track, edit);
  }
}
