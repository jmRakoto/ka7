import 'dart:io';

import 'package:flutter/services.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';

/// Tags of any song of the phone (Android), never damaging it:
/// 1. `ask`: the user's OK for a file of another app (Android 11+:
///    `MediaStore.createWriteRequest`; 10: the system's own question; 7 to
///    9: the storage permission). Refused: nothing is touched.
/// 2. `fetch`: a copy in Ka7's folder, where ffmpeg can work.
/// 3. The desktop [FfmpegTagWriter] on that copy: written, read back.
/// 4. `store`: the original rewritten from the copy (`ContentResolver`),
///    put back as it was if that fails, then scanned again.
///
/// Kotlin side: `TagChannel.kt`.
class AndroidTagWriter implements TagWriter {
  AndroidTagWriter({
    required this.run,
    required this.nativeDir,
    this._channel = const MethodChannel('mg.rakoto.ka7/tags'),
  });

  /// [Process.run] in the app.
  final RunProcess run;

  /// Where Android unpacked Ka7's ffmpeg (`libffmpeg.so`, `libffprobe.so`).
  final Future<String> Function() nativeDir;

  final MethodChannel _channel;

  @override
  Future<LibraryTrack> write(LibraryTrack track, TagEdit edit) async {
    if (!canEditTags(track)) {
      throw TagWriteFailure(TagWriteError.unsupportedFormat, track.format);
    }
    final uri = track.location;
    if (await _call('ask', {'uri': uri}) != 'granted') {
      throw const TagWriteFailure(TagWriteError.permissionDenied);
    }
    final local = File(
      (await _call('fetch', {'uri': uri, 'format': track.format}))! as String,
    );
    final backup = File('${local.path}.backup');
    try {
      await local.copy(backup.path);
      final dir = await nativeDir();
      await FfmpegTagWriter(
        run: run,
        ffmpeg: '$dir/libffmpeg.so',
        ffprobe: '$dir/libffprobe.so',
      ).write(track.copyWith(location: local.path), edit);
      await _call('store', {
        'uri': uri,
        'path': local.path,
        'backup': backup.path,
      });
    } finally {
      for (final file in [local, backup]) {
        if (await file.exists()) await file.delete();
      }
    }
    return edit.applyTo(track);
  }

  Future<Object?> _call(String method, Map<String, Object?> arguments) async {
    try {
      return await _channel.invokeMethod<Object?>(method, arguments);
    } on PlatformException catch (error) {
      throw TagWriteFailure(
        error.code == 'missing'
            ? TagWriteError.fileMissing
            : TagWriteError.unknown,
        error.message ?? error.code,
      );
    }
  }
}

/// Where Android unpacked Ka7's native programs (ffmpeg, ffprobe).
Future<String> androidNativeDir() async => (await const MethodChannel(
  'mg.rakoto.ka7/tags',
).invokeMethod<String>('nativeDir'))!;
