import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/features/player/player_controller.dart';
import 'package:ka7/features/player/track.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';

import '../../helpers/fake_media_backend.dart';

const _a = Track(title: 'Tanalahy ny foko', videoId: 'a', path: '/m/a.mp3');
const _b = Track(title: 'Somambisamby', videoId: 'b', path: '/m/b.mp3');
const _c = Track(title: 'Veloma Mahaleo', videoId: 'c', path: '/m/c.mp3');
const _zoo = Track(title: 'Me at the zoo', videoId: 'jNQXAC9IVRw');

void main() {
  _listens();
  late FakeMediaBackend backend;
  late PlayerController player;
  var gone = <String>{};
  var online = true;
  var offlineReason = FailureReason.network;

  setUp(() {
    backend = FakeMediaBackend();
    gone = {};
    online = true;
    offlineReason = FailureReason.network;
    player = PlayerController(
      backend: backend,
      // Gone, or moved since (Android files them in Music/Ka7 afterwards).
      locate: (track) async => switch (track.path) {
        final path? when gone.contains(path) => null,
        '/m/moved.mp3' => 'content://media/external/audio/media/7',
        final path => path,
      },
      streamUrl: (videoId, {required video}) async {
        if (!online) {
          throw ProbeFailure(offlineReason, 'offline');
        }
        return 'https://stream/$videoId${video ? '/video' : ''}';
      },
    );
  });

  group('playing', () {
    test('plays the chosen file of a list', () async {
      await player.playAll([_a, _b, _c], start: 1);

      expect(backend.opened, ['/m/b.mp3']);
      expect(player.current, _b);
      expect(player.playing, isTrue);
    });

    test('plays a file from where it really is now', () async {
      await player.playAll([
        const Track(title: 'Moved', videoId: 'm', path: '/m/moved.mp3'),
      ]);

      expect(backend.opened, ['content://media/external/audio/media/7']);
    });

    test('plays an online video from its stream address', () async {
      await player.playAll([_zoo]);

      expect(backend.opened, ['https://stream/jNQXAC9IVRw']);
    });

    test('asks for the video stream of a video', () async {
      await player.playAll([
        const Track(title: 'Me at the zoo', videoId: 'z', video: true),
      ]);

      expect(backend.opened, ['https://stream/z/video']);
    });

    test('tells the backend a video is coming, not a song', () async {
      await player.playAll([
        const Track(title: 'Me at the zoo', videoId: 'z', video: true),
        _a,
      ]);
      await player.next();

      expect(backend.openedVideo, [true, false]);
    });

    test('says when an online track cannot be read', () async {
      online = false;
      await player.playAll([_zoo]);

      expect(player.error, PlayerError.offline);
      expect(player.playing, isFalse);
      expect(backend.opened, isEmpty);
    });

    test('an out of date engine that could not update is a connection '
        'problem too', () async {
      online = false;
      offlineReason = FailureReason.engineOutdated;
      await player.playAll([_zoo]);

      expect(player.error, PlayerError.offline);
    });

    test('toggle pauses, then plays again', () async {
      await player.playAll([_a]);
      await player.toggle();
      expect(player.playing, isFalse);
      await player.toggle();
      expect(player.playing, isTrue);
      expect(backend.calls, ['open', 'pause', 'play']);
    });

    test('follows position and length from the backend', () async {
      await player.playAll([_a]);
      backend
        ..lasts(const Duration(minutes: 4))
        ..at(const Duration(seconds: 30));

      expect(player.duration, const Duration(minutes: 4));
      expect(player.position, const Duration(seconds: 30));
    });

    test('stop pauses back at the start, the track still there', () async {
      await player.playAll([_a, _b]);
      backend.at(const Duration(minutes: 1));
      await player.stop();

      expect(player.playing, isFalse);
      expect(player.position, Duration.zero);
      expect(player.current, _a);
      expect(
        backend.calls,
        containsAllInOrder(['pause', 'seek 0:00:00.000000']),
      );
    });

    test('close empties the player', () async {
      await player.playAll([_a, _b]);
      await player.close();

      expect(player.current, isNull);
      expect(player.tracks, isEmpty);
      expect(backend.calls.last, 'stop');
    });
  });

  group('moving', () {
    test('next and previous play the next and previous tracks', () async {
      await player.playAll([_a, _b, _c]);
      await player.next();
      await player.next();
      await player.previous();

      expect(backend.opened, ['/m/a.mp3', '/m/b.mp3', '/m/c.mp3', '/m/b.mp3']);
    });

    test('previous after a few seconds starts the track again', () async {
      await player.playAll([_a, _b], start: 1);
      backend.at(const Duration(seconds: 12));
      await player.previous();

      expect(player.current, _b);
      expect(backend.calls.last, 'seek 0:00:00.000000');
    });

    test('a finished track goes on to the next one', () async {
      await player.playAll([_a, _b]);
      backend.finish();
      await pumpEventQueue();

      expect(player.current, _b);
      expect(backend.opened.last, '/m/b.mp3');
    });

    test('the queue ends on its last track, paused', () async {
      await player.playAll([_a]);
      backend.finish();
      await pumpEventQueue();

      expect(player.playing, isFalse);
      expect(player.current, _a);
    });

    test('repeat one plays a finished track again', () async {
      await player.playAll([_a, _b]);
      player.setRepeat(Repeat.one);
      backend.finish();
      await pumpEventQueue();

      expect(backend.opened, ['/m/a.mp3', '/m/a.mp3']);
    });

    test('jumpTo plays a track of the queue', () async {
      await player.playAll([_a, _b, _c]);
      await player.jumpTo(2);

      expect(backend.opened.last, '/m/c.mp3');
    });

    test('seekBy jumps forward and back, within the track', () async {
      await player.playAll([_a]);
      backend
        ..lasts(const Duration(seconds: 30))
        ..at(const Duration(seconds: 25));
      await player.seekBy(const Duration(seconds: 10));
      expect(backend.calls.last, 'seek 0:00:30.000000');

      backend.at(const Duration(seconds: 4));
      await player.seekBy(const Duration(seconds: -10));
      expect(backend.calls.last, 'seek 0:00:00.000000');
    });
  });

  group('missing files', () {
    test('a deleted file is skipped and remembered', () async {
      gone = {'/m/a.mp3'};
      await player.playAll([_a, _b]);

      expect(backend.opened, ['/m/b.mp3']);
      expect(player.missing, {'/m/a.mp3'});
    });

    test('says so when every file is gone', () async {
      gone = {'/m/a.mp3', '/m/b.mp3'};
      await player.playAll([_a, _b]);

      expect(backend.opened, isEmpty);
      expect(player.error, PlayerError.missingFile);
      expect(player.playing, isFalse);
    });
  });

  group('queue', () {
    test('play next lands right after the current track', () async {
      await player.playAll([_a, _b]);
      await player.playNext(_c);

      expect(player.tracks, [_a, _c, _b]);
      expect(backend.opened, ['/m/a.mp3']);
    });

    test('enqueue adds at the end', () async {
      await player.playAll([_a]);
      await player.enqueue(_b);

      expect(player.tracks, [_a, _b]);
    });

    test('enqueue on an empty player starts playing', () async {
      await player.enqueue(_b);

      expect(backend.opened, ['/m/b.mp3']);
    });

    test('shuffle keeps the current track playing', () async {
      await player.playAll([_a, _b, _c]);
      player.setShuffle(true);

      expect(player.shuffled, isTrue);
      expect(player.current, _a);
      expect(player.tracks.toSet(), {_a, _b, _c});
    });

    test('removing the current track plays the next one', () async {
      await player.playAll([_a, _b, _c]);
      player.removeAt(0);
      await pumpEventQueue();

      expect(player.tracks, [_b, _c]);
      expect(backend.opened.last, '/m/b.mp3');
    });

    test('tells listeners when something changes', () async {
      var changes = 0;
      player.addListener(() => changes++);
      await player.playAll([_a]);

      expect(changes, greaterThan(0));
    });
  });
}

void _listens() {
  late FakeMediaBackend backend;
  late FakePlayStats stats;
  late PlayerController player;
  final noon = DateTime.utc(2026, 12, 3, 12);

  setUp(() {
    backend = FakeMediaBackend();
    stats = FakePlayStats();
    player = PlayerController(
      backend: backend,
      streamUrl: (videoId, {required video}) async => 'https://s/$videoId',
      stats: stats,
      now: () => noon,
    );
  });

  /// Plays on for [seconds], one second at a time, from [from].
  Future<void> listen(int seconds, {int from = 0}) async {
    for (var s = from + 1; s <= from + seconds; s++) {
      backend.at(Duration(seconds: s));
    }
    await pumpEventQueue();
  }

  const song = Track(title: 'Song', videoId: 'v1', path: '/m/song.mp3');

  group('listens', () {
    test('a song heard past 30 s counts once', () async {
      await player.playAll([song]);
      backend.lasts(const Duration(minutes: 4));
      await listen(29);
      expect(stats.plays, isEmpty);
      await listen(1, from: 29);
      expect(stats.plays, [('v1', noon)]);
      await listen(60, from: 30);
      expect(stats.plays, hasLength(1));
    });

    test('a short song counts past its half', () async {
      await player.playAll([song]);
      backend.lasts(const Duration(seconds: 40));
      await listen(19);
      expect(stats.plays, isEmpty);
      await listen(1, from: 19);
      expect(stats.plays, hasLength(1));
    });

    test('a pause and a resume do not count it again', () async {
      await player.playAll([song]);
      backend.lasts(const Duration(minutes: 4));
      await listen(40);
      await player.toggle();
      await player.toggle();
      await listen(40, from: 40);
      expect(stats.plays, hasLength(1));
    });

    test('a seek is not listening', () async {
      await player.playAll([song]);
      backend.lasts(const Duration(minutes: 4));
      await player.seek(const Duration(minutes: 3));
      await listen(29, from: 180);
      expect(stats.plays, isEmpty);
    });

    test('playing it again counts again', () async {
      await player.playAll([song]);
      backend.lasts(const Duration(minutes: 4));
      await listen(31);
      await player.jumpTo(0);
      await listen(31);
      expect(stats.plays, hasLength(2));
    });

    test('an online preview is not counted', () async {
      await player.playAll([const Track(title: 'Zoo', videoId: 'zoo')]);
      backend.lasts(const Duration(minutes: 4));
      await listen(60);
      expect(stats.plays, isEmpty);
    });

    test('a library song counts under its library id', () async {
      final track = Track.ofLibrary(
        LibraryTrack(
          id: '42',
          title: 'Ravorona',
          artist: 'Mahaleo',
          format: 'mp3',
          location: 'content://media/external/audio/media/42',
          added: noon,
        ),
      );
      expect(track.title, 'Ravorona');
      expect(track.path, 'content://media/external/audio/media/42');
      expect(track.format, MediaFormat.mp3);
      expect(track.video, isFalse);
      await player.playAll([track]);
      backend.lasts(const Duration(minutes: 4));
      await listen(31);
      expect(stats.plays, [('42', noon)]);
    });

    test('a file of a folder counts under its path', () async {
      await player.playAll([
        Track.ofFile(const MediaFile(path: '/d/x.ogg', name: 'x.ogg')),
      ]);
      backend.lasts(const Duration(minutes: 4));
      await listen(31);
      expect(stats.plays.single.$1, '/d/x.ogg');
    });
  });

  group('updateTrack', () {
    final iarivo = LibraryTrack(
      id: '42',
      title: 'Iarivo',
      format: 'mp3',
      location: 'content://media/42',
      added: DateTime(2026, 12, 1),
    );

    test('new tags show at once, the sound goes on', () async {
      await player.playAll([Track.ofLibrary(iarivo), _a]);
      var told = 0;
      player.addListener(() => told++);

      player.updateTrack(
        Track.ofLibrary(iarivo.copyWith(title: 'Iarivo (live)')),
      );

      expect(player.current?.title, 'Iarivo (live)');
      expect(
        [for (final t in player.tracks) t.title],
        ['Iarivo (live)', 'Tanalahy ny foko'],
      );
      expect(backend.opened, ['content://media/42']);
      expect(told, 1);
    });

    test('a track not in the queue: nothing told', () async {
      await player.playAll([_a]);
      var told = 0;
      player.addListener(() => told++);

      player.updateTrack(Track.ofLibrary(iarivo));

      expect(player.tracks, [_a]);
      expect(told, 0);
    });
  });
}
