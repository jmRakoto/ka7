// Real tag writing on files of every format, made by the ffmpeg of the PATH
// in a temporary folder (KA-28): `cd packages/ka7_engine_ytdlp &&
// fvm dart run tool/tag_check.dart`.
import 'dart:io';

import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';

Future<void> main() async {
  final folder = Directory.systemTemp.createTempSync('ka7_tag_check_');
  var failures = 0;
  Future<void> ffmpeg(List<String> args) async {
    final r = await Process.run('ffmpeg', [
      '-y',
      '-loglevel',
      'error',
      ...args,
    ]);
    if (r.exitCode != 0) {
      throw StateError('ffmpeg ${args.join(' ')}: ${r.stderr}');
    }
  }

  final cover = '${folder.path}/cover.jpg';
  final cover2 = '${folder.path}/cover2.png';
  await ffmpeg([
    '-f',
    'lavfi',
    '-i',
    'color=red:s=64x64',
    '-frames:v',
    '1',
    cover,
  ]);
  await ffmpeg([
    '-f',
    'lavfi',
    '-i',
    'color=blue:s=32x32',
    '-frames:v',
    '1',
    cover2,
  ]);
  const tone = ['-f', 'lavfi', '-i', 'sine=duration=4'];
  final makers = <String, List<String>>{
    'mp3': [
      ...tone,
      '-i',
      cover,
      '-map',
      '0',
      '-map',
      '1',
      '-c:a',
      'libmp3lame',
      '-c:v',
      'copy',
      '-disposition:v',
      'attached_pic',
    ],
    'm4a': [
      ...tone,
      '-i',
      cover,
      '-map',
      '0',
      '-map',
      '1',
      '-c:a',
      'aac',
      '-c:v',
      'copy',
      '-disposition:v',
      'attached_pic',
    ],
    'flac': [
      ...tone,
      '-i',
      cover,
      '-map',
      '0',
      '-map',
      '1',
      '-c:a',
      'flac',
      '-c:v',
      'copy',
      '-disposition:v',
      'attached_pic',
    ],
    'mp4': [
      '-f',
      'lavfi',
      '-i',
      'testsrc=s=64x48:d=4',
      ...tone,
      '-c:v',
      'mpeg4',
      '-c:a',
      'aac',
      '-shortest',
    ],
    'ogg': [...tone, '-c:a', 'vorbis', '-strict', '-2', '-ac', '2'],
    'opus': [...tone, '-c:a', 'libopus'],
  };
  final writer = FfmpegTagWriter(
    run: Process.run,
    ffmpeg: 'ffmpeg',
    ffprobe: 'ffprobe',
  );
  final cases = <String, ArtworkEdit>{
    'keep': const KeepArtwork(),
    'replace': ReplaceArtwork(cover2),
    'remove': const RemoveArtwork(),
  };
  for (final MapEntry(key: format, value: make) in makers.entries) {
    final path = '${folder.path}/song.$format';
    await ffmpeg([
      ...make,
      '-metadata',
      'title=Old',
      '-metadata',
      'artist=Before',
      path,
    ]);
    for (final MapEntry(key: name, value: artwork) in cases.entries) {
      final track = LibraryTrack(
        id: path,
        title: 'Old',
        format: format,
        location: path,
        added: DateTime.utc(2026, 12, 3),
      );
      final edit = TagEdit(
        title: 'Ravorona ($name)',
        artist: 'Mahaleo',
        album: name == 'remove' ? null : 'Volume 1',
        trackNumber: 3,
        year: 1977,
        artwork: artwork,
      );
      final ogg = format == 'ogg' || format == 'opus';
      try {
        await writer.write(track, edit);
        final ok = !(ogg && artwork is ReplaceArtwork);
        stdout.writeln('${ok ? 'ok  ' : 'FAIL'} $format $name');
        if (!ok) failures++;
      } on TagWriteFailure catch (f) {
        final expected =
            ogg &&
            artwork is ReplaceArtwork &&
            f.reason == TagWriteError.unsupportedFormat;
        stdout.writeln('${expected ? 'ok  ' : 'FAIL'} $format $name: $f');
        if (!expected) failures++;
      }
    }
    final left = folder.listSync().where((e) => e.path.contains('.ka7-tags.'));
    if (left.isNotEmpty) {
      stdout.writeln('FAIL leftover copy: $left');
      failures++;
    }
  }
  folder.deleteSync(recursive: true);
  stdout.writeln(failures == 0 ? 'all good' : '$failures failure(s)');
  exitCode = failures == 0 ? 0 : 1;
}
