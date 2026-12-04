import 'dart:io';
import 'dart:typed_data';

import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';
import 'package:test/test.dart';

void main() {
  final jpeg = [0xff, 0xd8, 0xff, 0xe0, 1, 2, 3];
  late List<List<String>> calls;

  setUp(() => calls = []);

  EmbeddedCovers covers({
    String? ffmpeg = '/opt/ka7/ffmpeg',
    ProcessResult? answer,
  }) => EmbeddedCovers(
    ffmpeg: () async => ffmpeg,
    run: (executable, arguments) async {
      expect(executable, '/opt/ka7/ffmpeg');
      calls.add(arguments);
      return answer ?? ProcessResult(1, 0, jpeg, '');
    },
  );

  test('the picture in the file, as ffmpeg copies it out', () async {
    final bytes = await covers().of('/home/me/Musique/song.mp3');

    expect(bytes, Uint8List.fromList(jpeg));
    expect(calls.single, [
      '-v', 'error', '-i', '/home/me/Musique/song.mp3', //
      '-an', '-map', '0:v:0', '-c:v', 'copy', '-frames:v', '1',
      '-f', 'image2pipe', '-',
    ]);
  });

  test('ffmpeg fails: no cover', () async {
    final bytes = await covers(
      answer: ProcessResult(1, 1, <int>[], 'Stream map matches no streams'),
    ).of('/a.mp3');

    expect(bytes, isNull);
  });

  test('nothing written: no cover', () async {
    expect(
      await covers(answer: ProcessResult(1, 0, <int>[], '')).of('/a.mp3'),
      isNull,
    );
  });

  test('no ffmpeg yet: no cover, nothing run', () async {
    expect(await covers(ffmpeg: null).of('/a.mp3'), isNull);
    expect(calls, isEmpty);
  });

  test('ffmpeg gone: no cover', () async {
    final gone = EmbeddedCovers(
      ffmpeg: () async => '/opt/ka7/ffmpeg',
      run: (_, _) async => throw const ProcessException('ffmpeg', []),
    );

    expect(await gone.of('/a.mp3'), isNull);
  });
}
