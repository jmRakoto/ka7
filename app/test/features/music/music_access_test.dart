import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/features/player/player_controller.dart';
import 'package:ka7/features/player/player_hub_screen.dart';
import 'package:ka7/features/settings/settings_screen.dart';
import 'package:ka7/settings/app_settings.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';
import 'package:ka7_store/ka7_store.dart';

import '../../helpers/fake_media_backend.dart';
import '../../helpers/pump_app.dart';

final _iarivo = LibraryTrack(
  id: '42',
  title: 'Iarivo',
  artist: 'Dama',
  format: 'mp3',
  location: 'content://media/42',
  added: DateTime(2026, 12, 1),
);

void main() {
  late Ka7Store store;
  late PlayerController player;
  late FakeLibrarySource source;
  late LibraryRepository repository;

  setUp(() async {
    store = Ka7Store.inMemory();
    player = PlayerController(backend: FakeMediaBackend());
    source = FakeLibrarySource(library: [_iarivo]);
    // A file downloaded with Ka7: shown even without access.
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
  });
  tearDown(() => store.close());

  Future<void> pumpHub(
    WidgetTester tester, {
    ValueListenable<bool>? shown,
  }) async {
    repository = LibraryRepository(source: source, index: FakeLibraryIndex());
    addTearDown(repository.dispose);
    await tester.runAsync(repository.open);
    tester.view.physicalSize = const Size(900, 1200);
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
        shown: shown,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The source answers outside the test's fake time.
  Future<void> tapReal(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  group('asked on the first opening of Musique (KA-32)', () {
    late ValueNotifier<bool> shown;
    setUp(() {
      shown = ValueNotifier(false);
      source
        ..state = LibraryAccess.denied
        ..answer = LibraryAccess.granted;
    });

    /// The source answers outside the test's fake time.
    Future<void> show(WidgetTester tester, bool value) async {
      shown.value = value;
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();
      }
    }

    testWidgets('not while out of sight', (tester) async {
      await pumpHub(tester, shown: shown);

      expect(source.requests, 0);
    });

    testWidgets('shown: the system question, then the music', (tester) async {
      await pumpHub(tester, shown: shown);

      await show(tester, true);

      expect(source.requests, 1);
      expect(find.text('Iarivo'), findsOneWidget);
      expect(find.text("Ka7 n'a pas accès à ta musique"), findsNothing);
    });

    testWidgets('on screen from the start: asked too', (tester) async {
      shown.value = true;
      await pumpHub(tester, shown: shown);
      await show(tester, true);

      expect(source.requests, 1);
    });

    testWidgets('refused: the message, and not asked again', (tester) async {
      source.answer = LibraryAccess.denied;
      await pumpHub(tester, shown: shown);

      await show(tester, true);
      await show(tester, false);
      await show(tester, true);

      expect(source.requests, 1);
      expect(find.text("Ka7 n'a pas accès à ta musique"), findsOneWidget);
    });

    testWidgets('asked at an earlier launch: not again', (tester) async {
      await store.setSetting('music.accessAsked', '1');
      await pumpHub(tester, shown: shown);

      await show(tester, true);

      expect(source.requests, 0);
    });

    testWidgets('already given: nothing asked', (tester) async {
      source.state = LibraryAccess.granted;
      await pumpHub(tester, shown: shown);

      await show(tester, true);

      expect(source.requests, 0);
    });
  });

  group('no access to the music', () {
    testWidgets("says so, offers access, shows Ka7's own files", (
      tester,
    ) async {
      source.state = LibraryAccess.denied;
      await pumpHub(tester);

      expect(find.text("Ka7 n'a pas accès à ta musique"), findsOneWidget);
      expect(find.text("Autoriser l'accès"), findsOneWidget);
      expect(find.text('Tanalahy ny foko'), findsOneWidget);
      expect(find.text('Iarivo'), findsNothing);
    });

    testWidgets('access given: the whole music, no more message', (
      tester,
    ) async {
      source
        ..state = LibraryAccess.denied
        ..answer = LibraryAccess.granted;
      await pumpHub(tester);

      await tapReal(tester, find.text("Autoriser l'accès"));

      expect(source.requests, 1);
      expect(find.text('Iarivo'), findsOneWidget);
      expect(find.text("Ka7 n'a pas accès à ta musique"), findsNothing);
    });

    testWidgets('refused again: the message stays', (tester) async {
      source
        ..state = LibraryAccess.denied
        ..answer = LibraryAccess.denied;
      await pumpHub(tester);

      await tapReal(tester, find.text("Autoriser l'accès"));

      expect(source.requests, 1);
      expect(find.text("Ka7 n'a pas accès à ta musique"), findsOneWidget);
    });

    testWidgets('given in the system settings: shown on coming back', (
      tester,
    ) async {
      source.state = LibraryAccess.denied;
      await pumpHub(tester);

      source.state = LibraryAccess.granted;
      // Away in the system settings, then back.
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      expect(find.text('Iarivo'), findsOneWidget);
    });

    testWidgets('desktop, nothing to ask: no message', (tester) async {
      source.state = LibraryAccess.notNeeded;
      await pumpHub(tester);

      expect(find.text("Ka7 n'a pas accès à ta musique"), findsNothing);
      expect(find.text('Iarivo'), findsOneWidget);
    });
  });

  group('empty library', () {
    for (final view in ['Titres', 'Artistes', 'Albums']) {
      testWidgets('$view: says no music was found', (tester) async {
        source.library = [];
        await pumpHub(tester);

        await tester.tap(find.textContaining('$view ·'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Aucune musique trouvée'), findsOneWidget);
      });
    }
  });

  group('Settings, Musique card', () {
    late AppSettings settings;
    late List<String?> picked;

    setUp(() async {
      settings = await AppSettings.load(store, const {
        MediaFormat.mp3: '/home/me/Musique/Ka7',
        MediaFormat.mp4: '/home/me/Vidéos/Ka7',
      });
      picked = [];
    });

    Future<void> pumpSettings(
      WidgetTester tester, {
      LibrarySource? library,
      bool desktop = false,
    }) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpApp(
        tester,
        Scaffold(
          body: SettingsScreen(
            settings: settings,
            pickFolder: desktop
                ? () async => picked.isEmpty ? null : picked.removeAt(0)
                : null,
            library: library,
            scanFolders: desktop,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Android: access refused, then given from here', (
      tester,
    ) async {
      source
        ..state = LibraryAccess.denied
        ..answer = LibraryAccess.granted;
      await pumpSettings(tester, library: source);

      expect(find.text('Musique'), findsOneWidget);
      expect(find.text('Accès refusé'), findsOneWidget);
      await tapReal(tester, find.text('Autoriser'));

      expect(source.requests, 1);
      expect(find.text('Accès autorisé'), findsOneWidget);
      expect(find.text('Autoriser'), findsNothing);
    });

    testWidgets('desktop: the music folder by default, not Ka7 alone', (
      tester,
    ) async {
      await pumpSettings(tester, desktop: true);

      expect(find.text('/home/me/Musique'), findsOneWidget);
      expect(find.byTooltip('Retirer ce dossier'), findsNothing);
    });

    testWidgets('desktop: adds a folder, then removes it', (tester) async {
      picked = ['/data/Mozika'];
      await pumpSettings(tester, desktop: true);

      await tester.tap(find.text('Ajouter un dossier'));
      await tester.pumpAndSettle();
      expect(find.text('/data/Mozika'), findsOneWidget);
      expect(settings.musicFolders, ['/home/me/Musique', '/data/Mozika']);

      await tester.tap(find.byTooltip('Retirer ce dossier').last);
      await tester.pumpAndSettle();
      expect(find.text('/data/Mozika'), findsNothing);
      expect(settings.musicFolders, ['/home/me/Musique']);
    });

    testWidgets('desktop: a folder already there is not added twice', (
      tester,
    ) async {
      picked = ['/home/me/Musique'];
      await pumpSettings(tester, desktop: true);

      await tester.tap(find.text('Ajouter un dossier'));
      await tester.pumpAndSettle();

      expect(settings.musicFolders, ['/home/me/Musique']);
    });

    testWidgets('the last folder stays: always one to read', (tester) async {
      await settings.addMusicFolder('/data/Mozika');
      await settings.removeMusicFolder('/home/me/Musique');
      await settings.removeMusicFolder('/data/Mozika');

      expect(settings.musicFolders, ['/data/Mozika']);
    });

    testWidgets('kept for the next launch', (tester) async {
      await settings.addMusicFolder('/data/Mozika');

      final again = await AppSettings.load(store, const {
        MediaFormat.mp3: '/home/me/Musique/Ka7',
        MediaFormat.mp4: '/home/me/Vidéos/Ka7',
      });

      expect(again.musicFolders, ['/home/me/Musique', '/data/Mozika']);
    });

    testWidgets('no music to read here: no Musique card', (tester) async {
      await pumpSettings(tester);

      expect(find.text('Musique'), findsNothing);
    });
  });
}
