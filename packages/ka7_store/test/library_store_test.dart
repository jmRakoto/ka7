import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_store/ka7_store.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

final _day = DateTime.utc(2026, 12, 3, 12);

LibraryTrack _track(String id, {DateTime? added, String? artist}) =>
    LibraryTrack(
      id: id,
      title: 'Track $id',
      artist: artist,
      format: 'mp3',
      location: '/music/$id.mp3',
      added: added ?? _day,
    );

final _full = LibraryTrack(
  id: '42',
  title: 'Ravorona',
  artist: 'Mahaleo',
  album: 'Volume 1',
  trackNumber: 3,
  year: 1977,
  duration: const Duration(minutes: 4, seconds: 12, milliseconds: 345),
  format: 'flac',
  location: 'content://media/external/audio/media/42',
  artwork: '/covers/42.jpg',
  added: DateTime.utc(2026, 11, 2, 8, 30),
  fromKa7: true,
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Ka7Store store;
  setUp(() => store = Ka7Store.inMemory());
  tearDown(() => store.close());

  group('library index', () {
    test('is empty before the first read', () async {
      expect(await store.libraryIndex(), isEmpty);
    });

    test('keeps every field of a track', () async {
      await store.replaceLibraryIndex([_full]);
      expect(await store.libraryIndex(), [_full]);
    });

    test('keeps a track with few tags', () async {
      await store.replaceLibraryIndex([_track('a')]);
      expect(await store.libraryIndex(), [_track('a')]);
    });

    test(
      'a new read replaces it: gone tracks leave, changed ones change',
      () async {
        await store.replaceLibraryIndex([_track('a'), _track('b')]);
        await store.replaceLibraryIndex([
          _track('b', artist: 'Rossy'),
          _track('c'),
        ]);
        expect(await store.libraryIndex(), [
          _track('b', artist: 'Rossy'),
          _track('c'),
        ]);
      },
    );

    test('a failed replacement leaves the index as it was', () async {
      await store.replaceLibraryIndex([_track('a')]);
      // The same id twice breaks the primary key half way.
      await expectLater(
        store.replaceLibraryIndex([_track('b'), _track('b')]),
        throwsA(anything),
      );
      expect(await store.libraryIndex(), [_track('a')]);
    });
  });

  group('plays', () {
    Future<void> listen(List<String> ids) async {
      var at = _day;
      for (final id in ids) {
        await store.recordPlay(id, at = at.add(const Duration(minutes: 1)));
      }
    }

    test('nothing listened: empty lists', () async {
      expect(await store.mostPlayed(), isEmpty);
      expect(await store.recentlyPlayed(), isEmpty);
    });

    test('most played: by count, then the last listened first', () async {
      await listen(['a', 'b', 'b', 'c', 'a', 'b']);
      expect(await store.mostPlayed(), [
        const PlayCount('b', 3),
        const PlayCount('a', 2),
        const PlayCount('c', 1),
      ]);
      expect(await store.mostPlayed(limit: 1), [const PlayCount('b', 3)]);
    });

    test('most played: a tie goes to the one listened to last', () async {
      await listen(['a', 'b']);
      expect(await store.mostPlayed(), [
        const PlayCount('b', 1),
        const PlayCount('a', 1),
      ]);
    });

    test('most played: 50 at most by default', () async {
      await listen([for (var i = 0; i < 60; i++) 't$i']);
      expect(await store.mostPlayed(), hasLength(50));
    });

    test('recently played: last listened first, each once', () async {
      await listen(['a', 'b', 'a', 'c']);
      expect(await store.recentlyPlayed(), ['c', 'a', 'b']);
      expect(await store.recentlyPlayed(limit: 2), ['c', 'a']);
    });

    test('recently played: 25 at most by default', () async {
      await listen([for (var i = 0; i < 30; i++) 't$i']);
      expect(await store.recentlyPlayed(), hasLength(25));
    });

    test('plays outlive a track leaving the index', () async {
      await store.replaceLibraryIndex([_track('a')]);
      await listen(['a']);
      await store.replaceLibraryIndex([]);
      expect(await store.mostPlayed(), [const PlayCount('a', 1)]);
    });
  });

  test('recently added: within 30 days of the library, newest first', () async {
    await store.replaceLibraryIndex([
      _track('old', added: _day.subtract(const Duration(days: 31))),
      _track('edge', added: _day.subtract(const Duration(days: 30))),
      _track('new', added: _day.subtract(const Duration(days: 1))),
      _track('mid', added: _day.subtract(const Duration(days: 10))),
    ]);
    expect(await store.recentlyAdded(now: _day), ['new', 'mid', 'edge']);
    expect(
      await store.recentlyAdded(now: _day, within: const Duration(days: 5)),
      ['new'],
    );
  });

  test('upgrades a store from before the music library (v9)', () async {
    final folder = Directory.systemTemp.createTempSync('ka7_store_');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/ka7.sqlite');
    sqlite3.open(file.path)
      ..execute(File('test/fixtures/schema_v9.sql').readAsStringSync())
      ..close();

    final upgraded = Ka7Store.open(file);
    addTearDown(upgraded.close);

    expect(await upgraded.contains('yXs506QBhJY', MediaFormat.mp3), isTrue);
    expect(await upgraded.setting('language'), 'fr');
    final playlists = await upgraded.playlists();
    expect([for (final p in playlists) p.name], ['Soirée']);
    expect(await upgraded.playlistTracks(playlists.single.id), hasLength(1));

    expect(await upgraded.libraryIndex(), isEmpty);
    await upgraded.replaceLibraryIndex([_full]);
    await upgraded.recordPlay('42', _day);
    expect(await upgraded.libraryIndex(), [_full]);
    expect(await upgraded.mostPlayed(), [const PlayCount('42', 1)]);
  });
}
