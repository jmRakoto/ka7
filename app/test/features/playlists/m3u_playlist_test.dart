import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/features/player/player_controller.dart';
import 'package:ka7/features/player/player_hub_screen.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';
import 'package:ka7_store/ka7_store.dart';

import '../../helpers/fake_media_backend.dart';
import '../../helpers/fake_playlist_files.dart';
import '../../helpers/pump_app.dart';

final _added = DateTime(2026, 12, 1);

LibraryTrack _song(String title, {String? artist, String format = 'mp3'}) =>
    LibraryTrack(
      id: 'id-$title',
      title: title,
      artist: artist,
      format: format,
      location: 'content://media/$title',
      added: _added,
    );

final _hira = _song('Hira', artist: 'Mahaleo', format: 'flac');
final _iarivo = _song('Iarivo', artist: 'Dama');

/// Where each song really is on the device.
const _paths = {
  'content://media/Hira': '/music/Mahaleo/Hira.flac',
  'content://media/Iarivo': '/sdcard2/Dama/Iarivo.mp3',
};

void main() {
  late Ka7Store store;
  late PlayerController player;
  late FakeLibrarySource source;
  late FakePlaylistFiles files;

  setUp(() {
    store = Ka7Store.inMemory();
    player = PlayerController(backend: FakeMediaBackend());
    source = FakeLibrarySource(library: [_hira, _iarivo]);
    files = FakePlaylistFiles(paths: _paths);
  });
  tearDown(() => store.close());

  Future<void> pumpLists(WidgetTester tester) async {
    final repository = LibraryRepository(
      source: source,
      index: FakeLibraryIndex(),
    );
    addTearDown(repository.dispose);
    await tester.runAsync(repository.open);
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      PlayerHubScreen(
        store: store,
        player: player,
        changes: ValueNotifier(0),
        onOpenPlayer: () {},
        library: repository,
        playlistFiles: files,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Listes ·'));
    await tester.pumpAndSettle();
  }

  Future<int> party() async {
    final id = await store.createPlaylist('Soirée');
    await store.addAllToPlaylist(id, [
      PlaylistTrack.ofLibrary(_hira),
      PlaylistTrack.ofLibrary(_iarivo),
      PlaylistTrack.ofLibrary(_song('Gone')),
    ]);
    return id;
  }

  Future<void> exportFromMenu(WidgetTester tester) async {
    await tester.tap(find.text('Soirée'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Actions de la liste'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exporter (.m3u8)'));
    await tester.pumpAndSettle();
  }

  group('export', () {
    testWidgets('a list as an M3U8 file: paths, no copy of any song', (
      tester,
    ) async {
      await party();
      await pumpLists(tester);

      await exportFromMenu(tester);

      expect(files.written.keys, ['Soirée.m3u8']);
      expect(files.written['Soirée.m3u8'], '''
#EXTM3U
#EXTINF:-1,Mahaleo - Hira
../Mahaleo/Hira.flac
#EXTINF:-1,Dama - Iarivo
/sdcard2/Dama/Iarivo.mp3
''');
      expect(
        find.textContaining('Liste enregistrée : /music/Playlists/Soirée.m3u8'),
        findsOneWidget,
      );
      expect(find.textContaining('1 titre garde son chemin'), findsOneWidget);
      expect(find.textContaining('1 titre introuvable'), findsOneWidget);
    });

    testWidgets('no folder chosen: nothing written', (tester) async {
      await party();
      files.chosen = null;
      await pumpLists(tester);

      await exportFromMenu(tester);

      expect(files.written, isEmpty);
    });

    testWidgets('« Tout exporter »: every list, one folder asked once', (
      tester,
    ) async {
      await party();
      final route = await store.createPlaylist('Route/Nuit');
      await store.addToPlaylist(route, PlaylistTrack.ofLibrary(_hira));
      await pumpLists(tester);

      await tester.tap(find.text('Tout exporter'));
      await tester.pumpAndSettle();

      expect(files.folders, 1);
      expect(files.written.keys, ['Soirée.m3u8', 'Route_Nuit.m3u8']);
      expect(find.textContaining('2 listes enregistrées'), findsOneWidget);
    });
  });

  group('import', () {
    testWidgets('a copied M3U8: a new list of the songs found', (tester) async {
      files.picked = (
        name: 'Route.m3u8',
        folder: null,
        text: '''
#EXTM3U
#EXTINF:200,Dama - Iarivo
D:\\Zik\\Dama\\Iarivo.mp3
../Mahaleo/Hira.flac
../Lost/Gone.mp3
''',
      );
      await pumpLists(tester);

      await tester.tap(find.text('Importer une liste'));
      await tester.pumpAndSettle();

      final list = (await store.playlists()).single;
      expect(list.name, 'Route');
      expect(await store.playlistTracks(list.id), [
        PlaylistTrack.ofLibrary(_iarivo),
        PlaylistTrack.ofLibrary(_hira),
      ]);
      expect(
        find.textContaining('« Route » importée : 2 titres'),
        findsOneWidget,
      );
      expect(find.textContaining('1 titre introuvable'), findsOneWidget);
      expect(find.text('Route'), findsOneWidget);
    });

    testWidgets('a name already taken: « (2) »', (tester) async {
      await store.createPlaylist('Route');
      files.picked = (
        name: 'Route.m3u',
        folder: null,
        text: '../Mahaleo/Hira.flac',
      );
      await pumpLists(tester);

      await tester.tap(find.text('Importer une liste'));
      await tester.pumpAndSettle();

      expect(
        [for (final p in await store.playlists()) p.name],
        ['Route', 'Route (2)'],
      );
    });

    testWidgets('nothing of it here: no list made, says so', (tester) async {
      files.picked = (name: 'Route.m3u8', folder: null, text: '/x/Lost.mp3');
      await pumpLists(tester);

      await tester.tap(find.text('Importer une liste'));
      await tester.pumpAndSettle();

      expect(await store.playlists(), isEmpty);
      expect(find.textContaining('Aucun titre de cette liste'), findsOneWidget);
    });
  });

  testWidgets('without playlist files: no export, no import', (tester) async {
    await party();
    final repository = LibraryRepository(
      source: source,
      index: FakeLibraryIndex(),
    );
    addTearDown(repository.dispose);
    await tester.runAsync(repository.open);
    await pumpApp(
      tester,
      PlayerHubScreen(
        store: store,
        player: player,
        changes: ValueNotifier(0),
        onOpenPlayer: () {},
        library: repository,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Listes ·'));
    await tester.pumpAndSettle();

    expect(find.text('Importer une liste'), findsNothing);
    expect(find.text('Tout exporter'), findsNothing);
  });
}
