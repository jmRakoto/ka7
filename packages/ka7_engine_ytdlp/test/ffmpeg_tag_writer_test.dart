import 'dart:convert';
import 'dart:io';

import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';
import 'package:test/test.dart';

/// ffprobe's answer for a 3 s MP3 with [tags] and [covers].
String _probe(Map<String, String> tags, {int covers = 0, String d = '3.0'}) =>
    jsonEncode({
      'streams': [
        {
          'index': 0,
          'codec_type': 'audio',
          'disposition': {'attached_pic': 0},
        },
        for (var i = 0; i < covers; i++)
          {
            'index': i + 1,
            'codec_type': 'video',
            'disposition': {'attached_pic': 1},
          },
      ],
      'format': {'duration': d, 'tags': tags},
    });

const _asked = {
  'title': 'Ravorona',
  'artist': 'Mahaleo',
  'album': 'Volume 1',
  'track': '3',
  'date': '1977',
};
const _edit = TagEdit(
  title: 'Ravorona',
  artist: 'Mahaleo',
  album: 'Volume 1',
  trackNumber: 3,
  year: 1977,
);

/// Stands in for ffmpeg and ffprobe: ffmpeg writes [copy] to its output.
class _Tools {
  _Tools({this.written = _asked, this.ffmpegExit = 0, this.missing = false});

  Map<String, String> written;
  int ffmpegExit;
  bool missing;
  final calls = <List<String>>[];

  Future<ProcessResult> call(String executable, List<String> arguments) async {
    if (missing) throw const ProcessException('ffprobe', [], 'not found', 2);
    calls.add([executable, ...arguments]);
    final path = arguments.last;
    if (executable == 'ffmpeg') {
      if (ffmpegExit == 0) File(path).writeAsStringSync('new');
      return ProcessResult(1, ffmpegExit, '', ffmpegExit == 0 ? '' : 'boom');
    }
    final isCopy = path.contains('.ka7-tags.');
    return ProcessResult(1, 0, _probe(isCopy ? written : {'title': 'Old'}), '');
  }
}

void main() {
  _fromEngine();
  late Directory folder;
  late File song;
  late LibraryTrack track;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('ka7_tags_');
    song = File('${folder.path}/song.mp3')..writeAsStringSync('old');
    track = LibraryTrack(
      id: song.path,
      title: 'Old',
      format: 'mp3',
      location: song.path,
      added: DateTime.utc(2026, 12, 3),
    );
  });
  tearDown(() => folder.deleteSync(recursive: true));

  FfmpegTagWriter writer(_Tools tools) =>
      FfmpegTagWriter(run: tools.call, ffmpeg: 'ffmpeg', ffprobe: 'ffprobe');

  List<String> leftovers() => [
    for (final entry in folder.listSync()) entry.uri.pathSegments.last,
  ];

  test('writes a copy, reads it back, then replaces the file', () async {
    final tools = _Tools();
    final result = await writer(tools).write(track, _edit);

    expect(result, _edit.applyTo(track));
    expect(song.readAsStringSync(), 'new');
    expect(leftovers(), ['song.mp3']);
    final copy = '${folder.path}/.song.ka7-tags.mp3';
    expect(tools.calls.map((c) => c.first), ['ffprobe', 'ffmpeg', 'ffprobe']);
    expect(tools.calls[1].sublist(1), [
      ...tagWriteArgs(
        input: song.path,
        output: copy,
        format: 'mp3',
        edit: _edit,
        probed: ProbedFile.fromJson(
          jsonDecode(_probe({'title': 'Old'})) as Map<String, Object?>,
        ),
      ),
    ]);
    expect(tools.calls[2].last, copy);
  });

  test('a copy that reads wrong leaves the file as it was', () async {
    final tools = _Tools(written: {..._asked, 'artist': 'Mahale'});
    await expectLater(
      writer(tools).write(track, _edit),
      throwsA(
        isA<TagWriteFailure>()
            .having((f) => f.reason, 'reason', TagWriteError.verifyFailed)
            .having((f) => f.message, 'message', contains('artist')),
      ),
    );
    expect(song.readAsStringSync(), 'old');
    expect(leftovers(), ['song.mp3']);
  });

  test('ffmpeg failing leaves the file as it was', () async {
    final tools = _Tools(ffmpegExit: 1);
    await expectLater(
      writer(tools).write(track, _edit),
      throwsA(
        isA<TagWriteFailure>()
            .having((f) => f.reason, 'reason', TagWriteError.unknown)
            .having((f) => f.message, 'message', 'boom'),
      ),
    );
    expect(song.readAsStringSync(), 'old');
    expect(leftovers(), ['song.mp3']);
  });

  test('a file gone is said so, nothing run', () async {
    song.deleteSync();
    final tools = _Tools();
    await expectLater(
      writer(tools).write(track, _edit),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.fileMissing,
        ),
      ),
    );
    expect(tools.calls, isEmpty);
  });

  test('a format Ka7 cannot tag is refused, nothing run', () async {
    final tools = _Tools();
    await expectLater(
      writer(tools).write(track.copyWith(format: 'wav'), _edit),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.unsupportedFormat,
        ),
      ),
    );
    expect(tools.calls, isEmpty);
  });

  test('ffmpeg or ffprobe missing', () async {
    await expectLater(
      writer(_Tools(missing: true)).write(track, _edit),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.toolMissing,
        ),
      ),
    );
    expect(song.readAsStringSync(), 'old');
  });
}

void _fromEngine() {
  test('uses the ffmpeg found, and the ffprobe next to it', () {
    final writer = FfmpegTagWriter.of(
      const EngineStatus(ytDlp: '/a/yt-dlp', ffmpeg: '/opt/ka7/bin/ffmpeg'),
      run: Process.run,
    )!;
    expect(writer.ffmpeg, '/opt/ka7/bin/ffmpeg');
    expect(writer.ffprobe, '/opt/ka7/bin/ffprobe');
  });

  test('Windows: ffprobe.exe next to ffmpeg.exe', () {
    final writer = FfmpegTagWriter.of(
      const EngineStatus(ffmpeg: r'C:\Ka7\bin\ffmpeg.exe'),
      run: Process.run,
    )!;
    expect(writer.ffprobe, r'C:\Ka7\bin\ffprobe.exe');
  });

  test('no ffmpeg, no writer', () {
    expect(FfmpegTagWriter.of(const EngineStatus(), run: Process.run), isNull);
  });
}
