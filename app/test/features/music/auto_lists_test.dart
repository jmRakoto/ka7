import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/features/player/player_controller.dart';
import 'package:ka7/features/player/player_hub_screen.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';
import 'package:ka7_store/ka7_store.dart';

import '../../helpers/fake_media_backend.dart';
import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 12, 3, 12);

LibraryTrack _track(String id, String title, {int daysAgo = 90}) =>
    LibraryTrack(
      id: id,
      title: title,
      artist: 'Mahaleo',
      format: 'mp3',
      location: 'content://media/$id',
      added: _now.subtract(Duration(days: daysAgo)),
    );

final _iarivo = _track('1', 'Iarivo', daysAgo: 2);
final _lalana = _track('2', 'Lalana', daysAgo: 10);
final _bemidina = _track('3', 'Bemidina');

void main() {
  late Ka7Store store;
  late FakeMediaBackend backend;
  late PlayerController player;
  late FakePlayStats stats;
  late LibraryRepository repository;

  setUp(() {
    store = Ka7Store.inMemory();
    backend = FakeMediaBackend();
    player = PlayerController(backend: backend);
    final library = [_iarivo, _lalana, _bemidina];
    stats = FakePlayStats(library: library);
    repository = LibraryRepository(
      source: FakeLibrarySource(library: library),
      index: FakeLibraryIndex(),
    );
  });
  tearDown(() => store.close());

  void listen(LibraryTrack track, int times, {int hoursAgo = 1}) {
    for (var i = 0; i < times; i++) {
      stats.plays.add((
        track.id,
        _now.subtract(Duration(hours: hoursAgo, minutes: i)),
      ));
    }
  }

  Future<void> pumpLists(WidgetTester tester) async {
    addTearDown(repository.dispose);
    await tester.runAsync(repository.open);
    tester.view.physicalSize = const Size(900, 1600);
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
        stats: stats,
        now: () => _now,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Listes ·'));
    await tester.pumpAndSettle();
  }

  Finder card(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(ListTile));

  group('cards at the top of Listes', () {
    testWidgets('the three lists, each with its count', (tester) async {
      listen(_iarivo, 3);
      listen(_lalana, 1, hoursAgo: 5);
      await pumpLists(tester);

      for (final (name, count) in [
        ('Les plus écoutés', '2 titres'),
        ('Ajoutés récemment', '2 titres'),
        ('Écoutés récemment', '2 titres'),
      ]) {
        expect(
          find.descendant(of: card(name), matching: find.text(count)),
          findsOneWidget,
          reason: name,
        );
      }
    });

    testWidgets('nothing listened yet: none in them', (tester) async {
      await pumpLists(tester);

      expect(
        find.descendant(
          of: card('Les plus écoutés'),
          matching: find.text('0 titre'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('above the user lists, with no handle', (tester) async {
      await store.createPlaylist('Soirée');
      await pumpLists(tester);

      expect(
        tester.getTopLeft(find.text('Les plus écoutés')).dy,
        lessThan(tester.getTopLeft(find.text('Soirée')).dy),
      );
      expect(find.byIcon(Icons.drag_handle), findsOneWidget);
    });
  });

  group('pages', () {
    testWidgets('most played: rank and listens, most first', (tester) async {
      listen(_lalana, 1);
      listen(_iarivo, 3, hoursAgo: 5);
      await pumpLists(tester);

      await tester.tap(find.text('Les plus écoutés'));
      await tester.pumpAndSettle();

      expect(find.text('Mahaleo · 3 écoutes'), findsOneWidget);
      expect(find.text('Mahaleo · 1 écoute'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Iarivo')).dy,
        lessThan(tester.getTopLeft(find.text('Lalana')).dy),
      );
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('« Tout lire » plays them in the list order', (tester) async {
      listen(_lalana, 1);
      listen(_iarivo, 3, hoursAgo: 5);
      await pumpLists(tester);
      await tester.tap(find.text('Les plus écoutés'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tout lire'));
      await tester.pumpAndSettle();

      expect([for (final t in player.tracks) t.title], ['Iarivo', 'Lalana']);
      expect(player.current?.title, 'Iarivo');
    });

    testWidgets('a tap plays from that song, the list after it', (
      tester,
    ) async {
      listen(_lalana, 1);
      listen(_iarivo, 3, hoursAgo: 5);
      await pumpLists(tester);
      await tester.tap(find.text('Les plus écoutés'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lalana'));
      await tester.pumpAndSettle();

      expect(player.current?.title, 'Lalana');
      expect(player.tracks, hasLength(2));
    });

    testWidgets('« Lecture aléatoire » turns shuffle on', (tester) async {
      listen(_iarivo, 2);
      await pumpLists(tester);
      await tester.tap(find.text('Écoutés récemment'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lecture aléatoire'));
      await tester.pumpAndSettle();

      expect(player.shuffled, isTrue);
    });

    testWidgets('recently added: within 30 days, newest first', (tester) async {
      await pumpLists(tester);

      await tester.tap(find.text('Ajoutés récemment'));
      await tester.pumpAndSettle();

      expect(find.text('Bemidina'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Iarivo')).dy,
        lessThan(tester.getTopLeft(find.text('Lalana')).dy),
      );
    });

    testWidgets('recently played: last listened first', (tester) async {
      listen(_iarivo, 1, hoursAgo: 5);
      listen(_bemidina, 1);
      await pumpLists(tester);

      await tester.tap(find.text('Écoutés récemment'));
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Bemidina')).dy,
        lessThan(tester.getTopLeft(find.text('Iarivo')).dy),
      );
    });

    testWidgets('worked out again each time it opens', (tester) async {
      await pumpLists(tester);
      listen(_bemidina, 4);

      await tester.tap(find.text('Les plus écoutés'));
      await tester.pumpAndSettle();

      expect(find.text('Bemidina'), findsOneWidget);
      expect(find.text('Mahaleo · 4 écoutes'), findsOneWidget);
    });

    testWidgets('empty: says how it fills up', (tester) async {
      await pumpLists(tester);

      await tester.tap(find.text('Les plus écoutés'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Écoute de la musique'), findsOneWidget);
    });

    testWidgets('cannot be changed by hand', (tester) async {
      listen(_iarivo, 1);
      await pumpLists(tester);
      await tester.tap(find.text('Les plus écoutés'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.drag_handle), findsNothing);
      expect(find.byTooltip('Retirer de la liste'), findsNothing);
      expect(find.byTooltip('Renommer'), findsNothing);
      await tester.tap(find.byTooltip('Actions'));
      await tester.pumpAndSettle();
      expect(find.text('Ajouter à une liste…'), findsNothing);
    });
  });

  testWidgets('not offered by « Ajouter à une liste… »', (tester) async {
    await store.record(
      JobSucceeded(
        const PlannedDownload(
          source: Probe(title: 'Mahaleo', items: []),
          item: ProbeItem(videoId: 'yXs506QBhJY', title: 'Tanalahy ny foko'),
          index: 1,
        ),
        '/m/a.mp3',
      ),
      MediaFormat.mp3,
      DateTime(2026, 11, 2, 9),
    );
    await pumpApp(
      tester,
      PlayerHubScreen(
        store: store,
        player: player,
        changes: ValueNotifier(0),
        onOpenPlayer: () {},
        stats: stats,
        now: () => _now,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter à une liste…'));
    await tester.pumpAndSettle();

    expect(find.text('Les plus écoutés'), findsNothing);
  });

  testWidgets('no listening history here: no automatic lists', (tester) async {
    await pumpApp(
      tester,
      PlayerHubScreen(
        store: store,
        player: player,
        changes: ValueNotifier(0),
        onOpenPlayer: () {},
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Listes ·'));
    await tester.pumpAndSettle();

    expect(find.text('Les plus écoutés'), findsNothing);
  });
}
