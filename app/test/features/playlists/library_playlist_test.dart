import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/features/player/player_controller.dart';
import 'package:ka7/features/player/player_hub_screen.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';
import 'package:ka7_store/ka7_store.dart';

import '../../helpers/fake_media_backend.dart';
import '../../helpers/pump_app.dart';

final _added = DateTime(2026, 12, 1);

LibraryTrack _song(
  String title, {
  String? artist,
  String? album,
  int? number,
  String format = 'mp3',
}) => LibraryTrack(
  id: 'id-$title',
  title: title,
  artist: artist,
  album: album,
  trackNumber: number,
  format: format,
  location: 'content://media/$title',
  added: _added,
);

final _library = [
  _song('Ravorona', artist: 'Mahaleo', album: 'Zanaka', number: 2),
  _song('Hira', artist: 'Mahaleo', album: 'Zanaka', number: 1, format: 'flac'),
  _song('Iarivo', artist: 'Dama', album: 'Tokana', format: 'ogg'),
];

void main() {
  late Ka7Store store;
  late PlayerController player;
  late FakeMediaBackend backend;
  late FakeLibrarySource source;

  setUp(() {
    store = Ka7Store.inMemory();
    backend = FakeMediaBackend();
    player = PlayerController(backend: backend);
    source = FakeLibrarySource(library: _library);
  });
  tearDown(() => store.close());

  Future<void> pumpHub(WidgetTester tester) async {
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
      ),
    );
    await tester.pumpAndSettle();
  }

  /// A video downloaded with Ka7: in Musique, not in the music library.
  Future<void> clip() => store.record(
    JobSucceeded(
      const PlannedDownload(
        source: Probe(title: 'Clips', playlistId: 'PLclips', items: []),
        item: ProbeItem(videoId: 'yXs506QBhJY', title: 'Clip Mahaleo'),
        index: 1,
      ),
      '/v/clip.mp4',
    ),
    MediaFormat.mp4,
    DateTime(2026, 11, 2, 9),
  );

  Future<void> openList(WidgetTester tester, String name) async {
    await tester.tap(find.textContaining('Listes ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  Finder inDialog(Finder finder) =>
      find.descendant(of: find.byType(AlertDialog), matching: finder);

  group('« Ajouter des titres »', () {
    testWidgets('offers all the music and the downloaded videos', (
      tester,
    ) async {
      final id = await store.createPlaylist('Soirée');
      await clip();
      await pumpHub(tester);
      await openList(tester, 'Soirée');

      await tester.tap(find.text('Ajouter des titres'));
      await tester.pumpAndSettle();

      expect(find.byType(CheckboxListTile), findsNWidgets(4));
      expect(inDialog(find.text('Mahaleo · FLAC')), findsOneWidget);
      await tester.tap(find.text('Hira'));
      await tester.tap(find.text('Clip Mahaleo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajouter 2 titres'));
      await tester.pumpAndSettle();

      // In the order shown: by title.
      final tracks = await store.playlistTracks(id);
      expect(tracks.first.path, '/v/clip.mp4');
      expect(tracks.first.format, MediaFormat.mp4);
      expect(tracks.last, PlaylistTrack.ofLibrary(_library[1]));
    });

    testWidgets('searches by artist and album too', (tester) async {
      await store.createPlaylist('Soirée');
      await pumpHub(tester);
      await openList(tester, 'Soirée');
      await tester.tap(find.text('Ajouter des titres'));
      await tester.pumpAndSettle();

      await tester.enterText(inDialog(find.byType(TextField)), 'tokana');
      await tester.pumpAndSettle();

      expect(find.byType(CheckboxListTile), findsOneWidget);
      expect(inDialog(find.text('Iarivo')), findsOneWidget);
    });

    testWidgets('Audio · Vidéo, as in Titres', (tester) async {
      await store.createPlaylist('Soirée');
      await clip();
      await pumpHub(tester);
      await openList(tester, 'Soirée');
      await tester.tap(find.text('Ajouter des titres'));
      await tester.pumpAndSettle();

      await tester.tap(inDialog(find.widgetWithText(ChoiceChip, 'Vidéo · 1')));
      await tester.pumpAndSettle();

      expect(find.byType(CheckboxListTile), findsOneWidget);
      expect(inDialog(find.text('Clip Mahaleo')), findsOneWidget);
    });
  });

  testWidgets('a song of the music: « Ajouter à une liste… » in its menu', (
    tester,
  ) async {
    final id = await store.createPlaylist('Soirée');
    await pumpHub(tester);

    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('Iarivo'),
          matching: find.byType(ListTile),
        ),
        matching: find.byTooltip('Actions'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter à une liste…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soirée'));
    await tester.pumpAndSettle();

    expect(await store.playlistTracks(id), [
      PlaylistTrack.ofLibrary(_library[2]),
    ]);
  });

  testWidgets('a whole album to a list, in its order', (tester) async {
    final id = await store.createPlaylist('Soirée');
    await pumpHub(tester);
    await tester.tap(find.textContaining('Albums ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zanaka'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Ajouter à une liste…'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soirée'));
    await tester.pumpAndSettle();

    expect(
      [for (final t in await store.playlistTracks(id)) t.title],
      ['Hira', 'Ravorona'],
    );
  });

  testWidgets('a list plays a song of the music where it is', (tester) async {
    final id = await store.createPlaylist('Soirée');
    await store.addToPlaylist(id, PlaylistTrack.ofLibrary(_library[1]));
    await pumpHub(tester);
    await openList(tester, 'Soirée');

    await tester.tap(find.widgetWithText(FilledButton, 'Tout lire'));
    await tester.pumpAndSettle();

    expect(backend.opened, ['content://media/Hira']);
    expect(player.current?.libraryId, 'id-Hira');
  });
}
