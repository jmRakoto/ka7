import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_store/ka7_store.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

final _flac = LibraryTrack(
  id: '42',
  title: 'Ravorona',
  artist: 'Mahaleo',
  album: 'Volume 1',
  format: 'flac',
  location: 'content://media/external/audio/media/42',
  added: DateTime.utc(2026, 12, 3),
);

const _downloaded = PlaylistTrack(
  videoId: 'yXs506QBhJY',
  title: 'Tanalahy ny foko',
  format: MediaFormat.mp3,
  path: '/m/a.mp3',
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('a song of the music library in a list', () {
    test('kept as the library has it: any format, its id', () {
      final track = PlaylistTrack.ofLibrary(_flac);

      expect(track.videoId, '42');
      expect(track.libraryId, '42');
      expect(track.title, 'Ravorona');
      expect(track.path, 'content://media/external/audio/media/42');
      expect(track.format, isNull);
      expect(track.formatName, 'flac');
    });

    test('a format Ka7 knows stays one', () {
      final track = PlaylistTrack.ofLibrary(_flac.copyWith(format: 'mp4'));

      expect(track.format, MediaFormat.mp4);
      expect(track.formatName, 'mp4');
    });

    test('read back as written, beside a downloaded file', () async {
      final store = Ka7Store.inMemory();
      addTearDown(store.close);
      final id = await store.createPlaylist('Soirée');

      await store.addAllToPlaylist(id, [
        _downloaded,
        PlaylistTrack.ofLibrary(_flac),
      ]);

      expect(await store.playlistTracks(id), [
        _downloaded,
        PlaylistTrack.ofLibrary(_flac),
      ]);
      expect((await store.playlists()).single.trackCount, 2);
    });

    test('added after what is there, in order', () async {
      final store = Ka7Store.inMemory();
      addTearDown(store.close);
      final id = await store.createPlaylist('Soirée');
      await store.addToPlaylist(id, _downloaded);

      await store.addAllToPlaylist(id, [PlaylistTrack.ofLibrary(_flac)]);

      expect(
        [for (final t in await store.playlistTracks(id)) t.title],
        ['Tanalahy ny foko', 'Ravorona'],
      );
    });
  });

  test('upgrades a store from before (v10): its lists kept', () async {
    final folder = Directory.systemTemp.createTempSync('ka7_store_');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/ka7.sqlite');
    sqlite3.open(file.path)
      ..execute(File('test/fixtures/schema_v10.sql').readAsStringSync())
      ..close();

    final upgraded = Ka7Store.open(file);
    addTearDown(upgraded.close);

    final id = (await upgraded.playlists()).single.id;
    final kept = (await upgraded.playlistTracks(id)).single;
    expect(kept.format, MediaFormat.mp3);
    expect(kept.libraryId, isNull);
    await upgraded.addToPlaylist(id, PlaylistTrack.ofLibrary(_flac));
    expect((await upgraded.playlistTracks(id)).last.libraryId, '42');
  });
}
