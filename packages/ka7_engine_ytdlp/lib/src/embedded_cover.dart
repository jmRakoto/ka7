import 'dart:io';
import 'dart:typed_data';

import 'ytdlp_extractor.dart';

/// The cover inside a music file (an attached picture), copied out by
/// ffmpeg as it is stored: JPEG or PNG bytes.
final class EmbeddedCovers {
  EmbeddedCovers({required this.ffmpeg, required this.run});

  /// Where ffmpeg is; null while the engine is not installed.
  final Future<String?> Function() ffmpeg;

  /// Must give stdout as bytes (`Process.run(…, stdoutEncoding: null)`).
  final RunProcess run;

  /// The picture of the file at [path]; null when it has none, or none
  /// can be read now.
  Future<Uint8List?> of(String path) async {
    final executable = await ffmpeg();
    if (executable == null) return null;
    try {
      final result = await run(executable, [
        '-v', 'error', '-i', path, //
        '-an', '-map', '0:v:0', '-c:v', 'copy', '-frames:v', '1',
        '-f', 'image2pipe', '-',
      ]);
      final out = result.stdout;
      if (result.exitCode != 0 || out is! List<int> || out.isEmpty) {
        return null;
      }
      return Uint8List.fromList(out);
    } on ProcessException {
      return null;
    }
  }
}
