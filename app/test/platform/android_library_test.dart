import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/platform/android_library.dart';
import 'package:ka7_core/ka7_core.dart';

const _channel = MethodChannel('mg.rakoto.ka7/library');

/// A row as `LibraryChannel.kt` sends it.
Map<String, Object?> _row({
  String id = '42',
  String? title = 'Ravorona',
  String? artist = 'Mahaleo',
  String? album = 'Volume 1',
  int? track = 3,
  int? year = 1977,
  int? durationMs = 252345,
  String name = '03 - Ravorona.MP3',
  String? artwork = 'content://media/external/audio/albumart/7',
  int added = 1764748800, // 2025-12-03 08:00 UTC
  bool fromKa7 = false,
}) => {
  'id': id,
  'title': title,
  'artist': artist,
  'album': album,
  'track': track,
  'year': year,
  'durationMs': durationMs,
  'name': name,
  'location': 'content://media/external/audio/media/$id',
  'artwork': artwork,
  'added': added,
  'fromKa7': fromKa7,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<MethodCall> calls;
  late Map<String, Object? Function()> answers;

  setUp(() {
    calls = [];
    answers = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          return answers[call.method]?.call();
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );

  final source = AndroidLibrarySource();

  group('access', () {
    test('reads granted and denied', () async {
      answers['access'] = () => 'granted';
      expect(await source.access(), LibraryAccess.granted);
      answers['access'] = () => 'denied';
      expect(await source.access(), LibraryAccess.denied);
    });

    test('a request gives the answer of the user', () async {
      answers['request'] = () => 'granted';
      expect(await source.requestAccess(), LibraryAccess.granted);
      expect(calls.single.method, 'request');
    });

    test('an unknown answer counts as denied', () async {
      answers['access'] = () => null;
      expect(await source.access(), LibraryAccess.denied);
    });
  });

  group('tracks', () {
    test('turns each row into a track', () async {
      answers['tracks'] = () => [_row(fromKa7: true)];
      expect(await source.tracks(), [
        LibraryTrack(
          id: '42',
          title: 'Ravorona',
          artist: 'Mahaleo',
          album: 'Volume 1',
          trackNumber: 3,
          year: 1977,
          duration: const Duration(milliseconds: 252345),
          format: 'mp3',
          location: 'content://media/external/audio/media/42',
          artwork: 'content://media/external/audio/albumart/7',
          added: DateTime.utc(2025, 12, 3, 8),
          fromKa7: true,
        ),
      ]);
    });

    test('leaves out what MediaStore does not know', () async {
      answers['tracks'] = () => [
        _row(
          artist: '<unknown>',
          album: null,
          track: 0,
          year: 0,
          durationMs: 0,
          artwork: null,
        ),
      ];
      final track = (await source.tracks()).single;
      expect(track.artist, isNull);
      expect(track.album, isNull);
      expect(track.trackNumber, isNull);
      expect(track.year, isNull);
      expect(track.duration, isNull);
      expect(track.artwork, isNull);
    });

    test('a blank title falls back to the file name', () async {
      answers['tracks'] = () => [_row(title: ' ', name: 'Raha.ogg')];
      final track = (await source.tracks()).single;
      expect(track.title, 'Raha');
      expect(track.format, 'ogg');
    });

    test('drops the disc from the track number (1003 → 3)', () async {
      answers['tracks'] = () => [_row(track: 2003)];
      expect((await source.tracks()).single.trackNumber, 3);
    });

    test('nothing readable (Android 7 to 9 without access): empty', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            _channel,
            (call) async => throw PlatformException(code: 'denied'),
          );
      expect(await source.tracks(), isEmpty);
    });
  });

  group('artwork', () {
    test('asks for the cover of an album, at 512 px', () async {
      answers['artwork'] = () => Uint8List.fromList([0xff, 0xd8, 1]);

      final bytes = await source.artwork(
        'content://media/external/audio/albumart/7',
      );

      expect(bytes, [0xff, 0xd8, 1]);
      expect(calls.single.method, 'artwork');
      expect(calls.single.arguments, {
        'address': 'content://media/external/audio/albumart/7',
        'size': 512,
      });
    });

    test('no cover: null', () async {
      answers['artwork'] = () => null;
      expect(await source.artwork('content://x/albumart/9'), isNull);
    });

    test('a failure: null', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            _channel,
            (call) async => throw PlatformException(code: 'boom'),
          );
      expect(await source.artwork('content://x/albumart/9'), isNull);
    });
  });
}
