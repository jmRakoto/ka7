import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/features/player/player_controller.dart';
import 'package:ka7/features/music/song_tile.dart';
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
  int? year,
  int seconds = 0,
  String format = 'mp3',
}) => LibraryTrack(
  id: 'id-$title',
  title: title,
  artist: artist,
  album: album,
  trackNumber: number,
  year: year,
  duration: seconds == 0 ? null : Duration(seconds: seconds),
  format: format,
  location: 'content://media/$title',
  added: _added,
);

/// Two albums of Mahaleo, a single of Dama, a file without tags.
final _library = [
  _song(
    'Hira 2',
    artist: 'Mahaleo',
    album: 'Zanaka',
    number: 2,
    year: 1990,
    seconds: 200,
  ),
  _song(
    'Hira 10',
    artist: 'Mahaleo',
    album: 'Zanaka',
    number: 1,
    year: 1990,
    seconds: 160,
    format: 'flac',
  ),
  _song('Lalana', artist: 'Mahaleo feat. Dama', album: 'Ambiaty', year: 1985),
  _song('Iarivo', artist: 'Dama', album: 'Tokana'),
  _song('Tsy fantatra'),
];

void main() {
  late Ka7Store store;
  late FakeMediaBackend backend;
  late PlayerController player;
  late FakeLibrarySource source;

  setUp(() {
    store = Ka7Store.inMemory();
    backend = FakeMediaBackend();
    player = PlayerController(backend: backend);
    source = FakeLibrarySource(library: _library);
  });
  tearDown(() => store.close());

  Future<void> pumpHub(
    WidgetTester tester, {
    Size size = const Size(1100, 1400),
    bool noLibrary = false,
  }) async {
    final repository = LibraryRepository(
      source: source,
      index: FakeLibraryIndex(),
    );
    addTearDown(repository.dispose);
    await tester.runAsync(repository.open);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      PlayerHubScreen(
        store: store,
        player: player,
        changes: ValueNotifier(0),
        onOpenPlayer: () {},
        library: noLibrary ? null : repository,
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder segment(String label) => find.descendant(
    of: find.byType(SegmentedButton<MusicView>),
    matching: find.textContaining(label),
  );

  Future<void> show(WidgetTester tester, String view) async {
    await tester.tap(segment(view));
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text).first).dy;

  group('Titres', () {
    testWidgets('every track of the library, by title', (tester) async {
      await pumpHub(tester);

      final titles = ['Hira 2', 'Hira 10', 'Iarivo', 'Lalana', 'Tsy fantatra'];
      for (var i = 1; i < titles.length; i++) {
        expect(
          top(tester, titles[i - 1]),
          lessThan(top(tester, titles[i])),
          reason: titles[i],
        );
      }
      expect(segment('Titres · 5'), findsOneWidget);
    });

    testWidgets('a row says artist, album and format', (tester) async {
      await pumpHub(tester);

      expect(find.text('Mahaleo · Zanaka · FLAC'), findsOneWidget);
      expect(find.text('MP3'), findsOneWidget, reason: 'no tags: format');
    });

    testWidgets('a tap plays it where it is, then the ones after it', (
      tester,
    ) async {
      await pumpHub(tester);

      await tester.tap(find.text('Iarivo'));
      await tester.pump();

      expect(backend.opened, ['content://media/Iarivo']);
      // Its listens counted under its library id (KA-19).
      expect(player.current!.libraryId, 'id-Iarivo');
      expect(
        [for (final t in player.tracks) t.title],
        ['Hira 2', 'Hira 10', 'Iarivo', 'Lalana', 'Tsy fantatra'],
      );
    });

    testWidgets('search finds by artist or album too', (tester) async {
      await pumpHub(tester);

      await tester.enterText(find.byType(TextField), 'tokana');
      await tester.pumpAndSettle();

      expect(find.text('Iarivo'), findsOneWidget);
      expect(find.text('Lalana'), findsNothing);
    });

    testWidgets('music only: no Audio · Vidéo choice', (tester) async {
      await pumpHub(tester);

      expect(find.byType(ChoiceChip), findsNothing);
    });

    testWidgets('thousands of tracks: only those on screen are built', (
      tester,
    ) async {
      source.library = [
        for (var i = 0; i < 3000; i++) _song('Hira $i', artist: 'A$i'),
      ];
      await pumpHub(tester);

      expect(find.byType(ListTile).evaluate().length, lessThan(100));
    });
  });

  group('Artistes', () {
    testWidgets('one row each, unknown last, with albums and tracks', (
      tester,
    ) async {
      await pumpHub(tester);
      await show(tester, 'Artistes');

      expect(segment('Artistes · 3'), findsOneWidget);
      expect(top(tester, 'Dama'), lessThan(top(tester, 'Mahaleo')));
      expect(top(tester, 'Mahaleo'), lessThan(top(tester, 'Artiste inconnu')));
      expect(find.text('2 albums · 3 titres'), findsOneWidget);
      expect(find.text('1 album · 1 titre'), findsOneWidget);
    });

    testWidgets('search by the artist\'s name', (tester) async {
      await pumpHub(tester);
      await show(tester, 'Artistes');

      await tester.enterText(
        find.widgetWithText(TextField, 'Chercher un artiste'),
        'dama',
      );
      await tester.pumpAndSettle();

      expect(find.text('Dama'), findsOneWidget);
      expect(find.text('Mahaleo'), findsNothing);
      expect(find.text('Artiste inconnu'), findsNothing);
      expect(segment('Artistes · 3'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Aucun artiste ne correspond.'), findsOneWidget);
    });

    testWidgets('each view keeps its own search', (tester) async {
      await pumpHub(tester);
      await tester.enterText(find.byType(TextField), 'tokana');
      await tester.pumpAndSettle();

      await show(tester, 'Artistes');
      expect(find.text('Mahaleo'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'dama');
      await tester.pumpAndSettle();

      await show(tester, 'Titres');
      expect(find.text('tokana'), findsOneWidget);
      expect(find.text('Iarivo'), findsOneWidget);
      expect(find.text('Lalana'), findsNothing);
      await show(tester, 'Artistes');
      expect(find.text('dama'), findsOneWidget);
      expect(find.text('Mahaleo'), findsNothing);
    });

    testWidgets("an artist's page: albums, then tracks to play", (
      tester,
    ) async {
      await pumpHub(tester);
      await show(tester, 'Artistes');

      await tester.tap(find.text('Mahaleo'));
      await tester.pumpAndSettle();

      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Zanaka'), findsOneWidget);
      expect(find.text('Ambiaty'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Tout lire'));
      await tester.pump();
      expect(
        [for (final t in player.tracks) t.title],
        ['Hira 2', 'Hira 10', 'Lalana'],
      );
    });

    testWidgets('from the artist to one of its albums', (tester) async {
      await pumpHub(tester);
      await show(tester, 'Artistes');
      await tester.tap(find.text('Mahaleo'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Zanaka'));
      await tester.pumpAndSettle();

      expect(find.text('1990 · 2 titres · 6 min'), findsOneWidget);
    });
  });

  group('Albums', () {
    testWidgets('a grid of 4 on desktop', (tester) async {
      await pumpHub(tester);
      await show(tester, 'Albums');

      expect(segment('Albums · 4'), findsOneWidget);
      final row = [
        for (final title in ['Ambiaty', 'Tokana', 'Zanaka', 'Album sans nom'])
          tester.getTopLeft(find.text(title)),
      ];
      expect({for (final at in row) at.dy}, hasLength(1), reason: 'one row');
    });

    testWidgets('search by album or artist', (tester) async {
      await pumpHub(tester);
      await show(tester, 'Albums');

      await tester.enterText(
        find.widgetWithText(TextField, 'Chercher un album ou un artiste'),
        'mahaleo',
      );
      await tester.pumpAndSettle();
      expect(find.text('Zanaka'), findsOneWidget);
      expect(find.text('Ambiaty'), findsOneWidget);
      expect(find.text('Tokana'), findsNothing);

      await tester.enterText(find.byType(TextField), 'tokana');
      await tester.pumpAndSettle();
      expect(find.text('Tokana'), findsOneWidget);
      expect(find.text('Zanaka'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Aucun album ne correspond.'), findsOneWidget);
    });

    testWidgets('a grid of 2 on a phone', (tester) async {
      await pumpHub(tester, size: const Size(400, 900));
      await show(tester, 'Albums');

      expect(top(tester, 'Ambiaty'), top(tester, 'Tokana'));
      expect(top(tester, 'Zanaka'), greaterThan(top(tester, 'Ambiaty')));
      expect(tester.takeException(), isNull);
    });

    testWidgets("an album's page: year, tracks in order, length", (
      tester,
    ) async {
      await pumpHub(tester);
      await show(tester, 'Albums');

      await tester.tap(find.text('Zanaka'));
      await tester.pumpAndSettle();

      expect(find.text('1990 · 2 titres · 6 min'), findsOneWidget);
      expect(top(tester, 'Hira 10'), lessThan(top(tester, 'Hira 2')));
      // Artist and album are the page's: length and format only.
      expect(find.text('2:40 · FLAC'), findsOneWidget);
      expect(find.text('Mahaleo · Zanaka · FLAC'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Tout lire'));
      await tester.pump();
      expect(backend.opened, ['content://media/Hira 10']);
      expect([for (final t in player.tracks) t.title], ['Hira 10', 'Hira 2']);
    });

    testWidgets('a tap on a track of the album plays from it', (tester) async {
      await pumpHub(tester);
      await show(tester, 'Albums');
      await tester.tap(find.text('Zanaka'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hira 2'));
      await tester.pump();

      expect(backend.opened, ['content://media/Hira 2']);
    });

    testWidgets('shuffles the album', (tester) async {
      await pumpHub(tester);
      await show(tester, 'Albums');
      await tester.tap(find.text('Zanaka'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lecture aléatoire'));
      await tester.pumpAndSettle();

      expect(player.shuffled, isTrue);
    });
  });

  testWidgets('a new read of the library shows without reopening', (
    tester,
  ) async {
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

    source.library = [..._library, _song('Vaovao', artist: 'Dama')];
    await tester.runAsync(repository.refresh);
    await tester.pumpAndSettle();

    expect(find.text('Vaovao'), findsOneWidget);
  });

  group('videos downloaded with Ka7 (not in the music library)', () {
    Future<void> clip({String path = '/v/Clips/clip.mp4'}) => store.record(
      JobSucceeded(
        const PlannedDownload(
          source: Probe(title: 'Clips', playlistId: 'PLclips', items: []),
          item: ProbeItem(videoId: 'yXs506QBhJY', title: 'Clip Mahaleo'),
          index: 1,
        ),
        path,
      ),
      MediaFormat.mp4,
      DateTime(2026, 11, 2, 9),
    );

    testWidgets('in Titres with the music, ready to play', (tester) async {
      await clip();
      await pumpHub(tester);

      expect(segment('Titres · 6'), findsOneWidget);
      expect(find.text('Clip Mahaleo'), findsOneWidget);
      expect(find.text('Iarivo'), findsOneWidget);

      await tester.tap(find.text('Clip Mahaleo'));
      await tester.pump();
      expect(player.current?.title, 'Clip Mahaleo');
      expect(player.current?.video, isTrue);
    });

    testWidgets('Audio · Vidéo: one kind only, played alone', (tester) async {
      await clip();
      await pumpHub(tester);

      expect(find.widgetWithText(ChoiceChip, 'Tout · 6'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Audio · 5'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Vidéo · 1'));
      await tester.pumpAndSettle();

      expect(find.text('Clip Mahaleo'), findsOneWidget);
      expect(find.text('Iarivo'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Tout lire'));
      await tester.pump();
      expect([for (final t in player.tracks) t.title], ['Clip Mahaleo']);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Audio · 5'));
      await tester.pumpAndSettle();
      // Still on the « now playing » card, no longer in the list.
      expect(
        find.descendant(
          of: find.byType(SongTile),
          matching: find.text('Clip Mahaleo'),
        ),
        findsNothing,
      );
      await tester.enterText(find.byType(TextField), 'tokana');
      await tester.pumpAndSettle();
      expect(find.text('Iarivo'), findsOneWidget);
      expect(find.text('Lalana'), findsNothing);
    });

    testWidgets('not an album nor an artist', (tester) async {
      await clip();
      await pumpHub(tester);

      await show(tester, 'Albums');
      expect(find.text('Clips'), findsNothing);
      expect(segment('Albums · 4'), findsOneWidget);
    });

    testWidgets('once when the library has it too', (tester) async {
      await clip(path: '/home/me/Musique/clip.mp4');
      source.library = [
        ..._library,
        LibraryTrack(
          id: '/home/me/Musique/clip.mp4',
          title: 'Clip Mahaleo',
          format: 'mp4',
          location: '/home/me/Musique/clip.mp4',
          added: _added,
        ),
      ];
      await pumpHub(tester);

      expect(find.text('Clip Mahaleo'), findsOneWidget);
    });
  });

  group('without the device music', () {
    Future<void> downloaded() => store.record(
      JobSucceeded(
        const PlannedDownload(
          source: Probe(title: 'Mahaleo', playlistId: 'PLmahaleo', items: []),
          item: ProbeItem(videoId: 'yXs506QBhJY', title: 'Tanalahy ny foko'),
          index: 1,
        ),
        '/m/a.mp3',
      ),
      MediaFormat.mp3,
      DateTime(2026, 11, 2, 9),
    );

    testWidgets('access refused: the files downloaded with Ka7', (
      tester,
    ) async {
      await downloaded();
      source.state = LibraryAccess.denied;
      await pumpHub(tester);

      expect(find.text('Tanalahy ny foko'), findsOneWidget);
      expect(find.text('Iarivo'), findsNothing);
    });

    testWidgets('no library on this device: the downloaded files', (
      tester,
    ) async {
      await downloaded();
      await pumpHub(tester, noLibrary: true);

      expect(find.text('Tanalahy ny foko'), findsOneWidget);
      await show(tester, 'Albums');
      expect(find.text('Mahaleo'), findsOneWidget, reason: 'its playlist');
    });
  });
}
