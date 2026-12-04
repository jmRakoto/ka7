import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/platform/android_playlists.dart';
import 'package:ka7/platform/desktop_playlists.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('desktop', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('ka7_m3u_'));
    tearDown(() => dir.deleteSync(recursive: true));

    DesktopPlaylistFiles files({String? chosen, String? picked}) =>
        DesktopPlaylistFiles(
          chooseFolder: () async => chosen,
          chooseFile: () async => picked,
        );

    test('writes the file in the folder, says its full path', () async {
      final shown = await files().write(dir.path, 'Soirée.m3u8', '#EXTM3U\n');

      expect(shown, '${dir.path}${Platform.pathSeparator}Soirée.m3u8');
      expect(File(shown).readAsStringSync(), '#EXTM3U\n');
    });

    test('real paths: the files that are there', () async {
      final song = File('${dir.path}/a.mp3')..writeAsStringSync('x');

      final paths = await files().realPaths([
        song.path,
        '${dir.path}/gone.mp3',
      ]);

      expect(paths, {song.path: song.path});
    });

    test('a picked file: its name, text and folder', () async {
      final m3u = File('${dir.path}/Route.m3u')
        ..writeAsBytesSync(utf8.encode('#EXTM3U\na.mp3\n'));

      final picked = await files(picked: m3u.path).pick();

      expect(picked?.name, 'Route.m3u');
      expect(picked?.text, '#EXTM3U\na.mp3\n');
      expect(picked?.folder, dir.path);
    });

    test('nothing picked or chosen: null', () async {
      expect(await files().pick(), isNull);
      expect(await files().folder(), isNull);
    });
  });

  group('Android', () {
    const channel = MethodChannel('mg.rakoto.ka7/playlists');
    late List<MethodCall> calls;

    setUp(() {
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return switch (call.method) {
              'folder' => '/storage/emulated/0/Music/Playlists',
              'write' => 'Music/Playlists/Soirée.m3u8',
              'realPaths' => {
                'content://media/1': '/storage/emulated/0/Music/a.mp3',
              },
              _ => null,
            };
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    final files = AndroidPlaylistFiles(chooseFile: () async => null);

    test('always Music/Playlists, no question', () async {
      expect(await files.folder(), '/storage/emulated/0/Music/Playlists');
    });

    test('written by Android, its place said as the user knows it', () async {
      final shown = await files.write(
        '/storage/emulated/0/Music/Playlists',
        'Soirée.m3u8',
        '#EXTM3U\n',
      );

      expect(shown, 'Music/Playlists/Soirée.m3u8');
      expect(calls.last.arguments, {
        'name': 'Soirée.m3u8',
        'text': '#EXTM3U\n',
      });
    });

    test('real paths asked in one call', () async {
      expect(
        await files.realPaths(['content://media/1', 'content://media/2']),
        {'content://media/1': '/storage/emulated/0/Music/a.mp3'},
      );
      expect(calls.single.arguments, {
        'locations': ['content://media/1', 'content://media/2'],
      });
    });

    test('a picked file: no folder (Android hands a copy)', () async {
      final dir = Directory.systemTemp.createTempSync('ka7_m3u_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final copy = File('${dir.path}/Route.m3u8')..writeAsStringSync('a.mp3');

      final picked = await AndroidPlaylistFiles(
        chooseFile: () async => copy.path,
      ).pick();

      expect(picked, (name: 'Route.m3u8', text: 'a.mp3', folder: null));
    });
  });
}
