import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';
import 'package:test/test.dart';

final _day = DateTime.utc(2026, 12, 3, 12);

LibraryTrack _track(String id, {DateTime? added}) => LibraryTrack(
  id: id,
  title: 'Track $id',
  format: 'mp3',
  location: '/music/$id.mp3',
  added: added ?? _day,
);

void main() {
  group('FakeLibrarySource', () {
    test('gives its tracks while access is granted', () async {
      final source = FakeLibrarySource(library: [_track('a'), _track('b')]);
      expect(await source.access(), LibraryAccess.granted);
      expect(await source.tracks(), [_track('a'), _track('b')]);
      expect(source.reads, 1);
    });

    test('gives its tracks when access is not needed', () async {
      final source = FakeLibrarySource(
        library: [_track('a')],
        state: LibraryAccess.notNeeded,
      );
      expect(await source.tracks(), [_track('a')]);
    });

    test('gives nothing while access is denied', () async {
      final source = FakeLibrarySource(
        library: [_track('a')],
        state: LibraryAccess.denied,
      );
      expect(await source.tracks(), isEmpty);
    });

    test('a request takes the user answer and is counted', () async {
      final source = FakeLibrarySource(
        library: [_track('a')],
        state: LibraryAccess.denied,
        answer: LibraryAccess.granted,
      );
      expect(await source.requestAccess(), LibraryAccess.granted);
      expect(await source.access(), LibraryAccess.granted);
      expect(await source.tracks(), [_track('a')]);
      expect(source.requests, 1);
    });

    test('a refused request keeps access denied', () async {
      final source = FakeLibrarySource(state: LibraryAccess.denied);
      expect(await source.requestAccess(), LibraryAccess.denied);
      expect(await source.access(), LibraryAccess.denied);
    });
  });

  group('FakePlayStats', () {
    test('records each listen in order', () async {
      final stats = FakePlayStats();
      await stats.recordPlay('a', _day);
      await stats.recordPlay('b', _day.add(const Duration(minutes: 5)));
      expect(stats.plays, [
        ('a', _day),
        ('b', _day.add(const Duration(minutes: 5))),
      ]);
    });

    test('most played: by count, then the last listened first', () async {
      final stats = FakePlayStats();
      var at = _day;
      for (final id in ['a', 'b', 'b', 'c', 'a', 'b']) {
        await stats.recordPlay(id, at = at.add(const Duration(minutes: 1)));
      }
      expect(await stats.mostPlayed(), [
        const PlayCount('b', 3),
        const PlayCount('a', 2),
        const PlayCount('c', 1),
      ]);
      expect(await stats.mostPlayed(limit: 1), [const PlayCount('b', 3)]);
    });

    test('most played: a tie goes to the one listened to last', () async {
      final stats = FakePlayStats();
      await stats.recordPlay('a', _day);
      await stats.recordPlay('b', _day.add(const Duration(hours: 1)));
      expect(await stats.mostPlayed(), [
        const PlayCount('b', 1),
        const PlayCount('a', 1),
      ]);
    });

    test('recently played: last listened first, each once', () async {
      final stats = FakePlayStats();
      var at = _day;
      for (final id in ['a', 'b', 'a', 'c']) {
        await stats.recordPlay(id, at = at.add(const Duration(minutes: 1)));
      }
      expect(await stats.recentlyPlayed(), ['c', 'a', 'b']);
      expect(await stats.recentlyPlayed(limit: 2), ['c', 'a']);
    });

    test('recently added: within 30 days, newest first', () async {
      final stats = FakePlayStats(
        library: [
          _track('old', added: _day.subtract(const Duration(days: 31))),
          _track('edge', added: _day.subtract(const Duration(days: 30))),
          _track('new', added: _day.subtract(const Duration(days: 1))),
          _track('mid', added: _day.subtract(const Duration(days: 10))),
        ],
      );
      expect(await stats.recentlyAdded(now: _day), ['new', 'mid', 'edge']);
      expect(
        await stats.recentlyAdded(now: _day, within: const Duration(days: 5)),
        ['new'],
      );
    });

    test('nothing listened: empty lists', () async {
      final stats = FakePlayStats();
      expect(await stats.mostPlayed(), isEmpty);
      expect(await stats.recentlyPlayed(), isEmpty);
    });
  });

  group('FakeTagWriter', () {
    test('records the write and returns the edited track', () async {
      final writer = FakeTagWriter();
      const edit = TagEdit(title: 'New', artist: 'Mahaleo');
      final result = await writer.write(_track('a'), edit);
      expect(result, edit.applyTo(_track('a')));
      expect(writer.writes, [(_track('a'), edit)]);
    });

    test('throws its failure and still records the attempt', () async {
      const failure = TagWriteFailure(TagWriteError.permissionDenied);
      final writer = FakeTagWriter(failure: failure);
      await expectLater(
        writer.write(_track('a'), const TagEdit(title: 'x')),
        throwsA(same(failure)),
      );
      expect(writer.writes, hasLength(1));
    });
  });
}
