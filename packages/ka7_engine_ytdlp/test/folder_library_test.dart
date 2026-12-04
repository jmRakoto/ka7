import 'dart:async';
import 'dart:io';

import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';
import 'package:test/test.dart';

/// Real ffprobe 9.0.2 output for files made by ffmpeg (see the fixtures).
String _fixture(String name) =>
    File('test/fixtures/ffprobe_$name.json').readAsStringSync();

final _monday = DateTime(2026, 11, 30, 9);

void main() {
  late Map<String, List<FoundFile>> folders;
  late Map<String, ProcessResult> answers;
  late List<String> probed;

  setUp(() {
    folders = {
      '/home/me/Musique': [
        (path: '/home/me/Musique/Mahaleo/song.mp3', modified: _monday),
        (path: '/home/me/Musique/Dama/song.flac', modified: _monday),
        (path: '/home/me/Musique/song.opus', modified: _monday),
        (path: '/home/me/Musique/untagged.wav', modified: _monday),
        (path: '/home/me/Musique/Mahaleo/cover.jpg', modified: _monday),
        (path: '/home/me/Musique/notes.txt', modified: _monday),
      ],
    };
    answers = {
      '/home/me/Musique/Mahaleo/song.mp3': ProcessResult(
        1,
        0,
        _fixture('song_mp3'),
        '',
      ),
      '/home/me/Musique/Dama/song.flac': ProcessResult(
        2,
        0,
        _fixture('song_flac'),
        '',
      ),
      '/home/me/Musique/song.opus': ProcessResult(
        3,
        0,
        _fixture('song_opus'),
        '',
      ),
      '/home/me/Musique/untagged.wav': ProcessResult(
        4,
        0,
        _fixture('untagged_wav'),
        '',
      ),
    };
    probed = [];
  });

  FolderLibrarySource source({
    List<String> read = const ['/home/me/Musique'],
    String? ffprobe = '/opt/ka7/ffprobe',
    RunProcess? run,
    List<String> ka7 = const [],
  }) => FolderLibrarySource(
    folders: () => read,
    ffprobe: () async => ffprobe,
    ka7Folders: () => ka7,
    listFiles: (folder) async => folders[folder] ?? const [],
    run:
        run ??
        (executable, arguments) async {
          expect(executable, '/opt/ka7/ffprobe');
          probed.add(arguments.last);
          return answers[arguments.last] ?? ProcessResult(0, 1, '', 'bad');
        },
  );

  LibraryTrack byPath(List<LibraryTrack> tracks, String path) =>
      tracks.singleWhere((t) => t.location == path);

  test('nothing to ask on desktop', () async {
    expect(await source().access(), LibraryAccess.notNeeded);
    expect(await source().requestAccess(), LibraryAccess.notNeeded);
  });

  test('tags of an MP3: title, artist, album, track, year, length', () async {
    final tracks = await source().tracks();

    final song = byPath(tracks, '/home/me/Musique/Mahaleo/song.mp3');
    expect(song.id, '/home/me/Musique/Mahaleo/song.mp3');
    expect(song.title, 'Ravorombazaha');
    expect(song.artist, 'Mahaleo feat. Dama');
    expect(song.album, 'Mahaleo');
    expect(song.trackNumber, 3);
    expect(song.year, 1974);
    expect(song.duration!.inMilliseconds, closeTo(2000, 100));
    expect(song.format, 'mp3');
    expect(song.added, _monday);
    expect(song.fromKa7, isFalse);
  });

  test('a cover in the file: the file itself for artwork', () async {
    folders['/home/me/Musique'] = [
      (path: '/home/me/Musique/covered.mp3', modified: _monday),
      (path: '/home/me/Musique/Mahaleo/song.mp3', modified: _monday),
    ];
    answers['/home/me/Musique/covered.mp3'] = ProcessResult(
      5,
      0,
      _fixture('covered_mp3'),
      '',
    );

    final tracks = await source().tracks();

    expect(
      byPath(tracks, '/home/me/Musique/covered.mp3').artwork,
      '/home/me/Musique/covered.mp3',
    );
    expect(byPath(tracks, '/home/me/Musique/Mahaleo/song.mp3').artwork, isNull);
  });

  test('FLAC tags in capitals', () async {
    final song = byPath(
      await source().tracks(),
      '/home/me/Musique/Dama/song.flac',
    );

    expect(song.title, 'Iarivo');
    expect(song.artist, 'Dama');
    expect(song.album, 'Ankoatra');
    expect(song.trackNumber, 7);
    expect(song.year, 2003);
    expect(song.format, 'flac');
  });

  test('Opus keeps its tags on the sound', () async {
    final song = byPath(await source().tracks(), '/home/me/Musique/song.opus');

    expect(song.title, 'Lalana');
    expect(song.artist, isNull);
  });

  test('no tags: the file name for a title', () async {
    final song = byPath(
      await source().tracks(),
      '/home/me/Musique/untagged.wav',
    );

    expect(song.title, 'untagged');
    expect(
      [song.artist, song.album, song.trackNumber, song.year],
      [null, null, null, null],
    );
  });

  test('only files that can be played', () async {
    final tracks = await source().tracks();

    expect(tracks, hasLength(4));
    expect(probed, isNot(contains('/home/me/Musique/notes.txt')));
  });

  test('folders inside each other: each file once', () async {
    folders['/home/me/Musique/Mahaleo'] = [
      (path: '/home/me/Musique/Mahaleo/song.mp3', modified: _monday),
    ];

    final tracks = await source(
      read: ['/home/me/Musique', '/home/me/Musique/Mahaleo'],
    ).tracks();

    expect(tracks, hasLength(4));
    expect(probed.where((p) => p.endsWith('song.mp3')), hasLength(1));
  });

  test('a file ffprobe cannot read: still there, by its name', () async {
    answers.remove('/home/me/Musique/song.opus');

    final song = byPath(await source().tracks(), '/home/me/Musique/song.opus');

    expect(song.title, 'song');
  });

  test('ffprobe fails even with some output: by its name', () async {
    answers['/home/me/Musique/song.opus'] = ProcessResult(
      3,
      1,
      _fixture('song_opus'),
      'Invalid data found when processing input',
    );

    final song = byPath(await source().tracks(), '/home/me/Musique/song.opus');

    expect(song.title, 'song');
  });

  test('no ffprobe yet: the files by their names, nothing run', () async {
    final tracks = await source(ffprobe: null).tracks();

    expect(tracks, hasLength(4));
    expect(probed, isEmpty);
    expect(byPath(tracks, '/home/me/Musique/Mahaleo/song.mp3').title, 'song');
  });

  test('ffprobe gone: like no ffprobe', () async {
    final tracks = await source(
      run: (_, _) async => throw const ProcessException('ffprobe', []),
    ).tracks();

    expect(tracks, hasLength(4));
  });

  test('at most 4 ffprobe at a time', () async {
    folders['/home/me/Musique'] = [
      for (var i = 0; i < 20; i++)
        (path: '/home/me/Musique/$i.mp3', modified: _monday),
    ];
    var running = 0, most = 0;
    final tracks = await source(
      run: (_, arguments) async {
        running++;
        most = running > most ? running : most;
        await Future<void>.delayed(const Duration(milliseconds: 5));
        running--;
        return ProcessResult(0, 0, _fixture('untagged_wav'), '');
      },
    ).tracks();

    expect(tracks, hasLength(20));
    expect(most, 4);
  });

  test("a file in Ka7's folder was downloaded with Ka7", () async {
    final tracks = await source(ka7: ['/home/me/Musique/Mahaleo']).tracks();

    expect(byPath(tracks, '/home/me/Musique/Mahaleo/song.mp3').fromKa7, true);
    expect(byPath(tracks, '/home/me/Musique/song.opus').fromKa7, false);
  });

  group('listFolder (real disk)', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('ka7_lib_'));
    tearDown(() => root.deleteSync(recursive: true));

    test('every file, subfolders included, with its date', () async {
      File('${root.path}/a.mp3').writeAsStringSync('');
      File('${root.path}/Album/b.flac')
        ..createSync(recursive: true)
        ..writeAsStringSync('');

      final found = await listFolder(root.path);

      expect([for (final f in found) f.path]..sort(), [
        '${root.path}/Album/b.flac',
        '${root.path}/a.mp3',
      ]);
      expect(found.first.modified.year, DateTime.now().year);
    });

    test('a folder that is not there: nothing', () async {
      expect(await listFolder('${root.path}/gone'), isEmpty);
    });
  });
}
