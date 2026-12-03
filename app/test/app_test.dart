import 'dart:io';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/features/settings/settings_screen.dart';
import 'package:ka7/app.dart';
import 'package:ka7/features/add_links/add_links_screen.dart';
import 'package:ka7/features/library/library_screen.dart';
import 'package:ka7/features/player/media_backend.dart';
import 'package:ka7/features/player/player_hub_screen.dart';
import 'package:ka7/features/player/player_controller.dart';
import 'package:ka7/features/player/track.dart';
import 'package:ka7/features/shell/ka7_shell.dart';
import 'package:ka7/l10n/app_localizations.dart';
import 'package:ka7/features/queue/finished_run.dart';
import 'package:ka7/features/queue/run_view.dart';
import 'package:ka7/platform/background_work.dart';
import 'package:ka7/platform/run_notifier.dart';
import 'package:ka7/settings/app_settings.dart';
import 'package:ka7/features/preview/preview_screen.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';
import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';
import 'package:ka7_store/ka7_store.dart';

import 'helpers/controlled_downloader.dart';
import 'helpers/fake_engine_setup.dart';
import 'helpers/fake_extractor.dart';
import 'helpers/fake_media_backend.dart';
import 'helpers/probes.dart';

const _sungByErick = Probe(
  title: 'Tsara',
  items: [
    ProbeItem(
      videoId: 'Xy7zA9bC1dE',
      title: 'Tsara',
      channel: 'Erick Manana',
      duration: Duration(minutes: 3),
    ),
  ],
);

const _erickSearch = SearchEntry('Erick', query: 'Erick');

final _extractor = FakeExtractor({
  'https://www.youtube.com/channel/UCx7eYvXnFq3o2Erick00001': Probe(
    title: 'Erick Manana',
    playlistId: 'UCx7eYvXnFq3o2Erick00001',
    isChannel: true,
    items: [..._sungByErick.items, ...ericMananaPlaylist.items],
  ),
  _erickSearch.url: Probe(
    title: 'Erick',
    isSearch: true,
    channels: const [
      ChannelRef(name: 'Erick Manana', channelId: 'UCx7eYvXnFq3o2Erick00001'),
    ],
    items: [..._sungByErick.items, ...hafatraVideo.items],
  ),
  'https://www.youtube.com/watch?v=Xy7zA9bC1dE': _sungByErick,
  'https://www.youtube.com/watch?v=Qm7tR2vLx9A': hafatraVideo,
  'https://www.youtube.com/playlist?list=PLe7rK2mErickManana01':
      ericMananaPlaylist,
});

void main() {
  late Ka7Store store;
  late ControlledDownloader downloader;
  late List<String> opened;
  late String? picked;

  setUp(() async {
    store = Ka7Store.inMemory();
    await store.setSetting('language', 'fr');
    await store.setSetting('onboarding.done', '1');
    downloader = ControlledDownloader();
    opened = [];
    picked = null;
  });
  tearDown(() => store.close());

  Future<void> pumpKa7(
    WidgetTester tester, {
    EngineSetup? setup,
    bool builtInEngine = false,
    bool canOpenFolders = true,
    bool canPickFolders = true,
    List<MediaFormat> formats = const [MediaFormat.mp3, MediaFormat.mp4],
    Stream<String>? shared,
    BackgroundWork? background,
    bool acceptDrops = false,
    RunNotifier? notifier,
    void Function(AppSettings settings)? onEngines,
    String Function(MediaFormat format)? shownFolder,
    VoidCallback? askNotifications,
    String? appVersion,
    Future<AppRelease?> Function()? latestRelease,
    Distribution distribution = Distribution.github,
    LibrarySource? librarySource,
    LibrarySource Function(MusicFolders folders)? folderLibrary,
    TagWriter? tagWriter,
    void Function(String url)? openUrl,
    FileExists? fileExists,
    Future<String?> Function(String path, MediaFormat format)? locateFile,
    Future<Destination?> Function()? pickDestination,
    MediaBackend Function()? mediaBackend,
    Extractor? extractor,
    Future<({String folder, String label})?> Function(String? from)?
    pickMediaFolder,
    Future<List<MediaFile>> Function(String folder)? listMediaFolder,
    void Function(PlayerController player, AppLocalizations l10n)? onPlayer,
    Size size = const Size(1280, 900),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Ka7App(
        engineSetup: builtInEngine ? null : setup ?? FakeEngineSetup.ready(),
        formats: formats,
        sharedLinks: shared,
        background: background,
        acceptDrops: acceptDrops,
        notifier: notifier,
        shownFolder: shownFolder,
        askNotifications: askNotifications,
        appVersion: appVersion,
        latestRelease: latestRelease,
        distribution: distribution,
        librarySource: librarySource,
        folderLibrary: folderLibrary,
        tagWriter: tagWriter,
        openUrl: openUrl,
        fileExists: fileExists,
        locateFile: locateFile,
        pickDestination: pickDestination,
        mediaBackend: mediaBackend,
        pickMediaFolder: pickMediaFolder,
        listMediaFolder: listMediaFolder,
        onPlayer: onPlayer,
        enginesFor: (status, settings) {
          onEngines?.call(settings);
          return (extractor: extractor ?? _extractor, downloader: downloader);
        },
        store: store,
        defaultFolders: const {
          MediaFormat.mp3: '/home/me/Musique',
          MediaFormat.mp4: '/home/me/Vidéos',
        },
        pickFolder: canPickFolders ? () async => picked : null,
        openFolder: canOpenFolders ? opened.add : null,
        now: () => DateTime(2026, 10, 30, 14, 5),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Pastes [links], opens the preview, then starts the download.
  Future<void> download(WidgetTester tester, String links) async {
    await tester.tap(_nav('Ajouter'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), links);
    await tester.pump();
    await tester.tap(find.text("Voir l'aperçu"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Télécharger'));
    await tester.pumpAndSettle();
  }

  group('search', () {
    Future<void> searchAndDownload(WidgetTester tester) async {
      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recherche YouTube'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Erick');
      await tester.pump();
      await tester.tap(find.text('Rechercher'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tsara'));
      await tester.pump();
      await tester.tap(find.text('Télécharger'));
      await tester.pumpAndSettle();
    }

    testWidgets('Add shows the last results again after a download', (
      tester,
    ) async {
      await pumpKa7(tester);
      await searchAndDownload(tester);
      expect(find.text('Tsara'), findsWidgets, reason: 'in the queue');

      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();

      expect(find.text('Recherche : Erick'), findsOneWidget);
      final sent = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, 'Tsara'),
      );
      expect(sent.value, isFalse);
      expect(find.text('Dans la file'), findsOneWidget);
    });

    testWidgets('the results tell when a video sent failed', (tester) async {
      await pumpKa7(tester);
      await searchAndDownload(tester);
      downloader.fail('Xy7zA9bC1dE', FailureReason.network);
      await tester.pumpAndSettle();

      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();

      expect(find.text('Dans la file'), findsNothing);
      expect(find.text('Échoué'), findsOneWidget);
    });

    testWidgets('a channel found opens with all its videos', (tester) async {
      await pumpKa7(tester);
      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recherche YouTube'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Erick');
      await tester.pump();
      await tester.tap(find.text('Rechercher'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Erick Manana').first);
      await tester.pumpAndSettle();

      expect(find.text('Recherche : Erick'), findsNothing);
      expect(find.text('Tsy Ferana'), findsOneWidget);
      expect(
        find.text(
          'Chaîne YouTube · ${1 + ericMananaPlaylist.items.length} titres',
        ),
        findsOneWidget,
        reason: 'every video of the channel',
      );
      expect(find.text('Suivre'), findsOneWidget, reason: 'the channel itself');
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Télécharger'),
            )
            .onPressed,
        isNull,
        reason: 'picked by hand: nothing ticked yet',
      );
    });

    testWidgets('remembers the searches, newest first, across launches', (
      tester,
    ) async {
      await pumpKa7(tester);
      await searchAndDownload(tester);
      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.text('Erick'), findsOneWidget, reason: 'a chip');
      expect(await store.setting('search.recent'), 'Erick');

      await tester.tap(find.byTooltip('Effacer les recherches récentes'));
      await tester.pumpAndSettle();
      expect(find.text('Recherches récentes'), findsNothing);
      expect(await store.setting('search.recent'), isNull);
    });

    testWidgets('searches again after coming back from the results', (
      tester,
    ) async {
      await pumpKa7(tester);
      Future<void> search() async {
        await tester.tap(find.text('Recherche YouTube'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Erick');
        await tester.pump();
        await tester.tap(find.text('Rechercher'));
        await tester.pumpAndSettle();
      }

      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();
      await search();
      expect(find.text('Recherche : Erick'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      await search();

      expect(find.text('Recherche : Erick'), findsOneWidget);
    });

    testWidgets('leaving the results gives an empty search field', (
      tester,
    ) async {
      await pumpKa7(tester);
      await searchAndDownload(tester);
      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.text('Rechercher'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });
  });

  group('welcome', () {
    testWidgets('presents Ka7 on first launch, then opens on Add', (
      tester,
    ) async {
      await store.setSetting('onboarding.done', null);
      await pumpKa7(tester);

      for (final title in [
        'Avant de commencer',
        'Bienvenue dans Ka7',
        'Ajoute de toutes les façons',
        'Vérifie avant de télécharger',
      ]) {
        expect(find.text(title), findsOneWidget);
        await tester.tap(find.text('Suivant'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Rien ne se perd'), findsOneWidget);
      await tester.tap(find.text('Commencer'));
      await tester.pumpAndSettle();

      expect(find.byType(AddLinksScreen), findsOneWidget);
      expect(await store.setting('onboarding.done'), '1');
    });

    testWidgets('tells how links come in, on this kind of device', (
      tester,
    ) async {
      await store.setSetting('onboarding.done', null);
      await pumpKa7(tester, acceptDrops: true);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Suivant'));
        await tester.pumpAndSettle();
      }

      expect(
        find.text('Cherche sur YouTube et coche les résultats'),
        findsOneWidget,
      );
      expect(
        find.text('Glisse un lien ou un fichier sur la fenêtre'),
        findsOneWidget,
      );
      expect(find.text("Partage depuis l'app YouTube vers Ka7"), findsNothing);
    });

    testWidgets('says a notification tells when downloads end', (tester) async {
      await store.setSetting('onboarding.done', null);
      await pumpKa7(tester);
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Suivant'));
        await tester.pumpAndSettle();
      }

      expect(
        find.text('Une notification te prévient quand tout est fini'),
        findsOneWidget,
      );
    });

    testWidgets('asks for notifications as soon as the pages are done', (
      tester,
    ) async {
      var asked = 0;
      await store.setSetting('onboarding.done', null);
      await pumpKa7(tester, askNotifications: () => asked++);
      expect(asked, 0);

      await tester.tap(find.text('Passer'));
      await tester.pumpAndSettle();

      expect(asked, 1);
    });

    testWidgets('does not ask again on later launches', (tester) async {
      var asked = 0;
      await pumpKa7(tester, askNotifications: () => asked++);

      expect(asked, 0);
    });

    testWidgets('goes back a page with Previous', (tester) async {
      await store.setSetting('onboarding.done', null);
      await pumpKa7(tester);
      await tester.tap(find.text('Suivant'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Précédent'));
      await tester.pumpAndSettle();

      expect(find.text('Avant de commencer'), findsOneWidget);
    });

    testWidgets('starts with the language and the theme, applied at once', (
      tester,
    ) async {
      await store.setSetting('onboarding.done', null);
      await pumpKa7(tester);
      ThemeMode mode() =>
          tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('Before we start'), findsOneWidget);
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      expect(mode(), ThemeMode.dark);
      expect(await store.setting('language'), 'en');
      expect(await store.setting('theme'), 'dark');
    });

    testWidgets('can be skipped at once', (tester) async {
      await store.setSetting('onboarding.done', null);
      await pumpKa7(tester);

      await tester.tap(find.text('Passer'));
      await tester.pumpAndSettle();

      expect(find.byType(AddLinksScreen), findsOneWidget);
      expect(await store.setting('onboarding.done'), '1');
    });

    testWidgets('is not shown again', (tester) async {
      await pumpKa7(tester);

      expect(find.text('Bienvenue dans Ka7'), findsNothing);
      expect(find.byType(AddLinksScreen), findsOneWidget);
    });

    testWidgets('comes before installing the missing tools', (tester) async {
      await store.setSetting('onboarding.done', null);
      await pumpKa7(
        tester,
        setup: FakeEngineSetup(missing: {EngineTool.ffmpeg}),
      );

      await tester.tap(find.text('Passer'));
      await tester.pumpAndSettle();

      expect(find.text('Une dernière étape'), findsOneWidget);
    });
  });

  group('navigation', () {
    testWidgets('opens on Add, with every section in the sidebar', (
      tester,
    ) async {
      await pumpKa7(tester);

      expect(find.byType(AddLinksScreen), findsOneWidget);
      expect(find.byType(NavigationRail), findsOneWidget);
      for (final label in ['Ajouter', 'File', 'Historique', 'Réglages']) {
        expect(find.text(label), findsWidgets, reason: label);
      }
    });

    group('music first (KA-20)', () {
      List<String> labels(WidgetTester tester) => [
        for (final element
            in find
                .descendant(
                  of: find.byType(NavigationRail),
                  matching: find.byType(Text),
                )
                .evaluate())
          (element.widget as Text).data!,
      ];

      Future<void> downloaded() => store.record(
        JobSucceeded(
          const PlannedDownload(
            source: hafatraVideo,
            item: ProbeItem(videoId: 'aB3dE5fG7hI', title: 'Tsy Ferana'),
            index: 1,
          ),
          '/home/me/Musique/Tsy Ferana.mp3',
        ),
        MediaFormat.mp3,
        DateTime(2026, 10, 30, 9),
      );

      testWidgets('Musique, Ajouter, File, Historique, Réglages', (
        tester,
      ) async {
        await pumpKa7(tester, mediaBackend: () => FakeMediaBackend());

        expect(labels(tester), [
          'Musique',
          'Ajouter',
          'File',
          'Historique',
          'Réglages',
        ]);
      });

      testWidgets('the same order in the bottom bar of a phone', (
        tester,
      ) async {
        await pumpKa7(
          tester,
          size: const Size(400, 800),
          mediaBackend: () => FakeMediaBackend(),
        );

        expect(
          [
            for (final d in tester.widgetList<NavigationDestination>(
              find.byType(NavigationDestination),
            ))
              d.label,
          ],
          ['Musique', 'Ajouter', 'File', 'Historique', 'Réglages'],
        );
      });

      testWidgets('without a player, no Musique section', (tester) async {
        await pumpKa7(tester);

        expect(labels(tester), ['Ajouter', 'File', 'Historique', 'Réglages']);
      });

      testWidgets('the history screen is titled Historique', (tester) async {
        await pumpKa7(tester);

        await tester.tap(_nav('Historique'));
        await tester.pumpAndSettle();

        expect(find.byType(LibraryScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(LibraryScreen),
            matching: find.text('Historique'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('the music screen is titled Musique', (tester) async {
        await pumpKa7(tester, mediaBackend: () => FakeMediaBackend());

        await tester.tap(_nav('Musique'));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(PlayerHubScreen),
            matching: find.text('Musique'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('opens on Musique when there is music', (tester) async {
        await downloaded();

        await pumpKa7(tester, mediaBackend: () => FakeMediaBackend());

        expect(find.byType(PlayerHubScreen), findsOneWidget);
        expect(find.byType(AddLinksScreen), findsNothing);
      });

      testWidgets('opens on Ajouter when there is no music yet', (
        tester,
      ) async {
        await pumpKa7(tester, mediaBackend: () => FakeMediaBackend());

        expect(find.byType(AddLinksScreen), findsOneWidget);
        expect(find.byType(PlayerHubScreen), findsNothing);
      });

      testWidgets('opens on Ajouter with music but no player', (tester) async {
        await downloaded();

        await pumpKa7(tester);

        expect(find.byType(AddLinksScreen), findsOneWidget);
      });

      // KA-32: songs of the device, none downloaded with Ka7.
      final song = LibraryTrack(
        id: '7',
        title: 'Carefree',
        artist: 'Kevin MacLeod',
        format: 'mp3',
        location: 'content://media/external/audio/media/7',
        added: DateTime.utc(2026, 12, 1),
      );

      testWidgets('opens on Musique when the device has music', (tester) async {
        await pumpKa7(
          tester,
          mediaBackend: () => FakeMediaBackend(),
          librarySource: FakeLibrarySource(library: [song]),
        );

        expect(find.byType(PlayerHubScreen), findsOneWidget);
        expect(find.byType(AddLinksScreen), findsNothing);
      });

      testWidgets('opens on Ajouter when the device has none', (tester) async {
        await pumpKa7(
          tester,
          mediaBackend: () => FakeMediaBackend(),
          librarySource: FakeLibrarySource(),
        );

        expect(find.byType(AddLinksScreen), findsOneWidget);
      });

      group('songs read late', () {
        late _LateSource source;
        setUp(() => source = _LateSource());

        /// The source answers, then the store writes the index.
        Future<void> songsCome(WidgetTester tester) async {
          source.read.complete([song]);
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pumpAndSettle();
        }

        Future<void> pumpLate(WidgetTester tester) => pumpKa7(
          tester,
          mediaBackend: () => FakeMediaBackend(),
          librarySource: source,
        );

        testWidgets('Musique once they come', (tester) async {
          await pumpLate(tester);
          expect(find.byType(AddLinksScreen), findsOneWidget);

          await songsCome(tester);

          expect(find.byType(PlayerHubScreen), findsOneWidget);
        });

        testWidgets('not when the user chose a section meanwhile', (
          tester,
        ) async {
          await pumpLate(tester);
          await tester.tap(_nav('Historique'));
          await tester.pumpAndSettle();

          await songsCome(tester);

          expect(find.byType(LibraryScreen), findsOneWidget);
          expect(find.byType(PlayerHubScreen), findsNothing);
        });

        testWidgets('not after 5 s', (tester) async {
          await pumpLate(tester);
          await tester.pump(const Duration(seconds: 6));

          await songsCome(tester);

          expect(find.byType(AddLinksScreen), findsOneWidget);
        });
      });

      testWidgets('music access asked when Musique first opens', (
        tester,
      ) async {
        final source = FakeLibrarySource(
          library: [song],
          state: LibraryAccess.denied,
          answer: LibraryAccess.granted,
        );
        await pumpKa7(
          tester,
          mediaBackend: () => FakeMediaBackend(),
          librarySource: source,
        );
        expect(source.requests, 0);

        await tester.tap(_nav('Musique'));
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pumpAndSettle();
        }

        expect(source.requests, 1);
        expect(find.text('Carefree'), findsOneWidget);
      });

      testWidgets('opens on Ajouter when music access is refused', (
        tester,
      ) async {
        await pumpKa7(
          tester,
          mediaBackend: () => FakeMediaBackend(),
          librarySource: FakeLibrarySource(
            library: [song],
            state: LibraryAccess.denied,
          ),
        );

        expect(find.byType(AddLinksScreen), findsOneWidget);
      });

      testWidgets('an interrupted queue comes before the music', (
        tester,
      ) async {
        await downloaded();
        await store.keepPending(
          [
            PlannedDownload(
              source: ericMananaPlaylist,
              item: ericMananaPlaylist.items.first,
              index: 1,
            ),
          ],
          MediaFormat.mp3,
          '/data/Mozika',
        );

        await pumpKa7(tester, mediaBackend: () => FakeMediaBackend());

        expect(find.text('File interrompue'), findsOneWidget);
        expect(find.byType(PlayerHubScreen), findsNothing);
      });
    });

    testWidgets('moves the sections to a bottom bar on a narrow window', (
      tester,
    ) async {
      await pumpKa7(tester, size: const Size(400, 800));

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    });

    group('phone held sideways (KA-4)', () {
      // Galaxy M36 sideways: wide enough for the sidebar, not tall enough.
      const sideways = Size(780, 360);

      // With the player, as on a phone: five sections.
      Future<void> pumpSideways(WidgetTester tester) => pumpKa7(
        tester,
        size: sideways,
        mediaBackend: () => FakeMediaBackend(),
      );

      testWidgets('the sidebar fits without overflowing', (tester) async {
        await pumpSideways(tester);

        expect(find.byType(NavigationRail), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Réglages is reached by scrolling the sidebar', (
        tester,
      ) async {
        await pumpSideways(tester);

        await tester.dragUntilVisible(
          _nav('Réglages'),
          find.byType(NavigationRail),
          const Offset(0, -80),
        );
        await tester.tap(_nav('Réglages'));
        await tester.pumpAndSettle();

        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(tester.getRect(_nav('Réglages')).bottom, lessThanOrEqualTo(360));
      });

      testWidgets('the sidebar leaves no empty strip at the bottom', (
        tester,
      ) async {
        await pumpSideways(tester);

        // Taller than the window when it scrolls, never shorter.
        expect(
          tester.getSize(find.byType(NavigationRail)).height,
          greaterThanOrEqualTo(360),
        );
      });
    });

    testWidgets('on desktop the sidebar fills the window and does not move', (
      tester,
    ) async {
      await pumpKa7(tester, mediaBackend: () => FakeMediaBackend());

      expect(tester.getSize(find.byType(NavigationRail)).height, 900);
      // Where it always was: logo on top, then the sections.
      expect(tester.getRect(_nav('Musique')).top, 117);
      await tester.drag(find.byType(NavigationRail), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getRect(_nav('Musique')).top, 117);
    });

    testWidgets('says the queue is empty before any download', (tester) async {
      await pumpKa7(tester);

      await tester.tap(find.text('File'));
      await tester.pumpAndSettle();

      expect(find.text('Aucun téléchargement en cours.'), findsOneWidget);
    });
  });

  group('download', () {
    testWidgets('goes from the preview to the queue, into the music folder', (
      tester,
    ) async {
      await pumpKa7(tester);

      await download(tester, 'Qm7tR2vLx9A');

      expect(find.byType(RunView), findsOneWidget);
      expect(
        downloader.requests.single.destination,
        '/home/me/Musique/Hafatra.mp3',
      );
    });

    testWidgets('adds links to the queue that is running', (tester) async {
      await pumpKa7(tester);

      await download(tester, 'Qm7tR2vLx9A');
      await download(tester, 'PLe7rK2mErickManana01');

      expect(find.byType(RunView), findsOneWidget);
      expect(find.text('0 / 3'), findsOneWidget);
    });

    testWidgets('skips what the archive holds, even checked again', (
      tester,
    ) async {
      await store.add('Qm7tR2vLx9A', MediaFormat.mp3);
      await pumpKa7(tester);
      await tester.enterText(find.byType(TextField), 'Qm7tR2vLx9A');
      await tester.pump();
      await tester.tap(find.text("Voir l'aperçu"));
      await tester.pumpAndSettle();

      expect(find.text('Déjà là'), findsOneWidget);
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.text('Télécharger'));
      await tester.pumpAndSettle();

      expect(downloader.requests, isEmpty);
      expect(find.text('1 déjà là'), findsOneWidget);
    });

    testWidgets('cancels one running video, the other goes on', (tester) async {
      await pumpKa7(tester);
      await download(tester, 'PLe7rK2mErickManana01');

      await tester.tap(find.byTooltip('Annuler ce titre').first);
      await tester.pumpAndSettle();
      expect(downloader.stopped, ['aB3dE5fG7hI']);
      downloader.finish('jK9lM1nO3pQ');
      await tester.pumpAndSettle();

      expect(find.text('1 réussi'), findsOneWidget);
      expect(find.text('1 annulé'), findsOneWidget);
    });

    testWidgets('drops one waiting video before it starts', (tester) async {
      await store.setSetting('downloads.concurrency', '1');
      await pumpKa7(tester);
      await download(tester, 'PLe7rK2mErickManana01');

      await tester.tap(find.byTooltip('Annuler ce titre').last);
      await tester.pumpAndSettle();
      downloader.finish('aB3dE5fG7hI');
      await tester.pumpAndSettle();

      expect(downloader.requests.map((r) => r.videoId), ['aB3dE5fG7hI']);
      expect(find.text('1 annulé'), findsOneWidget);
    });

    testWidgets('retries the failed videos', (tester) async {
      await pumpKa7(tester);
      await download(tester, 'Qm7tR2vLx9A');

      downloader.fail('Qm7tR2vLx9A', FailureReason.network);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tout réessayer'));
      await tester.pumpAndSettle();

      expect(downloader.requests, hasLength(2));
    });
  });

  group('music library', () {
    LibraryTrack song(String id) => LibraryTrack(
      id: id,
      title: 'Song $id',
      format: 'mp3',
      location: 'content://media/external/audio/media/$id',
      added: DateTime.utc(2026, 12, 3),
    );

    group('from folders (desktop)', () {
      late MusicFolders folders;
      late FakeLibrarySource source;
      LibrarySource made(MusicFolders given) {
        folders = given;
        return source = FakeLibrarySource();
      }

      Future<void> settle(WidgetTester tester) async {
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pumpAndSettle();
        }
      }

      testWidgets('reads the folders chosen in Settings, Ka7\'s own as '
          'downloads', (tester) async {
        await store.setSetting(
          'music.folders',
          '/home/me/Disques\n/mnt/Musique',
        );
        await pumpKa7(tester, folderLibrary: made);
        await settle(tester);

        expect(folders.read(), ['/home/me/Disques', '/mnt/Musique']);
        expect(folders.ka7(), ['/home/me/Musique']);
      });

      testWidgets('reads them again once settings are loaded and when a '
          'folder is added', (tester) async {
        late AppSettings settings;
        await pumpKa7(
          tester,
          folderLibrary: made,
          onEngines: (given) => settings = given,
        );
        await settle(tester);
        final before = source.reads;
        expect(before, greaterThanOrEqualTo(1));

        await settings.addMusicFolder('/mnt/Disques');
        await settle(tester);

        expect(source.reads, before + 1);
        expect(folders.read(), contains('/mnt/Disques'));
      });
    });

    testWidgets('is read at launch and kept in the index', (tester) async {
      final source = FakeLibrarySource(library: [song('1'), song('2')]);
      await pumpKa7(tester, librarySource: source);

      expect(source.reads, 1);
      expect(await store.libraryIndex(), [song('1'), song('2')]);
    });

    testWidgets('is read again once a download succeeds', (tester) async {
      final source = FakeLibrarySource(library: [song('1')]);
      await pumpKa7(tester, librarySource: source);
      source.library = [song('1'), song('hafatra')];

      await download(tester, 'Qm7tR2vLx9A');
      downloader.finish('Qm7tR2vLx9A');
      await tester.pumpAndSettle();

      expect(source.reads, 2);
      expect(await store.libraryIndex(), [song('1'), song('hafatra')]);
    });

    testWidgets('the tag writer reaches the shell (for the editor)', (
      tester,
    ) async {
      final writer = FakeTagWriter();
      await pumpKa7(tester, tagWriter: writer);

      expect(
        tester.widget<Ka7Shell>(find.byType(Ka7Shell)).tagWriter,
        same(writer),
      );
    });

    testWidgets('a failed download does not read it again', (tester) async {
      final source = FakeLibrarySource(library: [song('1')]);
      await pumpKa7(tester, librarySource: source);

      await download(tester, 'Qm7tR2vLx9A');
      downloader.fail('Qm7tR2vLx9A', FailureReason.network);
      await tester.pumpAndSettle();

      expect(source.reads, 1);
    });
  });

  group('deleted files', () {
    Future<void> previewHafatraAgain(WidgetTester tester) async {
      await download(tester, 'Qm7tR2vLx9A');
      downloader.finish('Qm7tR2vLx9A');
      await tester.pumpAndSettle();
      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Qm7tR2vLx9A');
      await tester.pump();
      await tester.tap(find.text("Voir l'aperçu"));
      await tester.pumpAndSettle();
    }

    testWidgets('a video whose file is there is already there', (tester) async {
      await pumpKa7(tester, fileExists: (_, _) async => true);
      await previewHafatraAgain(tester);

      expect(find.text('Réussi'), findsOneWidget, reason: 'this session');
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    });

    testWidgets('a video whose file was deleted is offered again', (
      tester,
    ) async {
      await pumpKa7(tester, fileExists: (_, _) async => false);
      await previewHafatraAgain(tester);

      expect(find.text('Déjà là'), findsNothing);
      expect(find.text('Réussi'), findsNothing);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    });
  });

  group('earlier runs', () {
    testWidgets('retry one video, then it is not offered again', (
      tester,
    ) async {
      await pumpKa7(tester);
      await download(tester, 'PLe7rK2mErickManana01');
      downloader
        ..fail('aB3dE5fG7hI', FailureReason.network)
        ..fail('jK9lM1nO3pQ', FailureReason.network);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Réessayer ce titre').first);
      await tester.pumpAndSettle();

      expect(downloader.requests, hasLength(3));
      expect(find.byTooltip('Réessayer ce titre'), findsOneWidget);
      expect(find.text('1 échoué'), findsOneWidget, reason: 'one left');
    });

    testWidgets('a run whose videos all went again leaves the list', (
      tester,
    ) async {
      await pumpKa7(tester);
      await download(tester, 'Qm7tR2vLx9A');
      downloader.fail('Qm7tR2vLx9A', FailureReason.network);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Réessayer ce titre'));
      await tester.pumpAndSettle();

      expect(find.text('Plus tôt'), findsNothing);
      expect(find.text('0 / 1'), findsOneWidget);
    });

    testWidgets('fold under Earlier once done, the running one above', (
      tester,
    ) async {
      await pumpKa7(tester);
      await download(tester, 'Qm7tR2vLx9A');
      downloader.finish('Qm7tR2vLx9A');
      await tester.pumpAndSettle();
      await download(tester, 'PLe7rK2mErickManana01');

      expect(find.text('Plus tôt'), findsOneWidget);
      expect(find.text('1 réussi'), findsOneWidget);
      expect(
        find.text('MP3 · audio · /home/me/Musique · 14:05'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('0 / 2')).dy,
        lessThan(tester.getTopLeft(find.text('Plus tôt')).dy),
      );
    });

    testWidgets('one is removed by sliding it away, and can come back', (
      tester,
    ) async {
      await pumpKa7(tester);
      await download(tester, 'Qm7tR2vLx9A');
      downloader.finish('Qm7tR2vLx9A');
      await tester.pumpAndSettle();
      await download(tester, 'Xy7zA9bC1dE');
      downloader.finish('Xy7zA9bC1dE');
      await tester.pumpAndSettle();
      expect(find.byType(FinishedRun), findsNWidgets(2));

      await tester.fling(
        find.byType(FinishedRun).first,
        const Offset(-600, 0),
        1500,
      );
      await tester.pumpAndSettle();

      expect(find.byType(FinishedRun), findsOneWidget);
      expect(find.text('File retirée'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(find.byType(FinishedRun), findsNWidgets(2));
    });

    testWidgets('fade away when cleared, instead of vanishing', (tester) async {
      await pumpKa7(tester);
      await download(tester, 'Qm7tR2vLx9A');
      downloader.finish('Qm7tR2vLx9A');
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Retirer les files terminées'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final opacities = tester
          .widgetList<FadeTransition>(
            find.ancestor(
              of: find.text('1 réussi'),
              matching: find.byType(FadeTransition),
            ),
          )
          .map((fade) => fade.opacity.value);
      expect(opacities, contains(inExclusiveRange(0, 1)));
      await tester.pumpAndSettle();
      expect(find.text('1 réussi'), findsNothing);
    });

    testWidgets('are cleared, the running one stays', (tester) async {
      await pumpKa7(tester);
      await download(tester, 'Qm7tR2vLx9A');
      downloader.finish('Qm7tR2vLx9A');
      await tester.pumpAndSettle();
      await download(tester, 'PLe7rK2mErickManana01');

      await tester.tap(find.byTooltip('Retirer les files terminées'));
      await tester.pumpAndSettle();

      expect(find.text('Plus tôt'), findsNothing);
      expect(find.text('1 réussi'), findsNothing);
      expect(find.text('0 / 2'), findsOneWidget);
    });
  });

  group('library', () {
    /// Hafatra, Tsara and Tsy Ferana, already downloaded, in the library.
    Future<void> openLibraryOfThreeForSwipes(WidgetTester tester) async {
      for (final (i, (source, item)) in [
        (hafatraVideo, hafatraVideo.items.single),
        (_sungByErick, _sungByErick.items.single),
        (ericMananaPlaylist, ericMananaPlaylist.items[1]),
      ].indexed) {
        await store.add(item.videoId, MediaFormat.mp3);
        await store.record(
          JobSucceeded(
            PlannedDownload(source: source, item: item, index: 1),
            '/home/me/Musique/${item.title}.mp3',
          ),
          MediaFormat.mp3,
          DateTime(2026, 10, 30, 9 + i),
        );
      }
      await pumpKa7(tester);
      await tester.tap(_nav('Historique'));
      await tester.pumpAndSettle();
    }

    /// Opens the ⋮ menu of the row titled [title].
    Future<void> openActions(WidgetTester tester, String title) async {
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(ListTile, title),
          matching: find.byTooltip('Actions'),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> downloadHafatra(WidgetTester tester) async {
      await download(tester, 'Qm7tR2vLx9A');
      downloader.finish('Qm7tR2vLx9A');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Historique'));
      await tester.pumpAndSettle();
    }

    testWidgets('lists what was downloaded, with format and date', (
      tester,
    ) async {
      await pumpKa7(tester);

      await downloadHafatra(tester);

      expect(find.text('Hafatra'), findsOneWidget);
      expect(find.text("Aujourd'hui"), findsOneWidget);
      expect(find.text('MP3'), findsOneWidget);
      expect(find.text('Réussi'), findsOneWidget);
    });

    testWidgets('groups what was downloaded by day', (tester) async {
      for (final (i, at) in [
        DateTime(2026, 10, 30, 9),
        DateTime(2026, 10, 29, 20),
        DateTime(2026, 10, 1, 8),
      ].indexed) {
        await store.record(
          JobSucceeded(
            PlannedDownload(
              source: ericMananaPlaylist,
              item: ericMananaPlaylist.items[i],
              index: i + 1,
            ),
            '/home/me/Musique/$i.mp3',
          ),
          MediaFormat.mp3,
          at,
        );
      }
      await pumpKa7(tester);
      await tester.tap(_nav('Historique'));
      await tester.pumpAndSettle();

      final today = tester.getTopLeft(find.text("Aujourd'hui")).dy;
      final yesterday = tester.getTopLeft(find.text('Hier')).dy;
      final october = tester.getTopLeft(find.text('jeudi 1 octobre')).dy;
      expect(today, lessThan(yesterday));
      expect(yesterday, lessThan(october));
    });

    testWidgets('shows only the failed ones, counted', (tester) async {
      PlannedDownload song(int i) => PlannedDownload(
        source: ericMananaPlaylist,
        item: ericMananaPlaylist.items[i],
        index: i + 1,
      );
      await store.record(
        JobSucceeded(song(0), '/home/me/Musique/a.mp3'),
        MediaFormat.mp3,
        DateTime(2026, 10, 30, 9),
      );
      await store.record(
        JobFailed(song(1), FailureReason.private),
        MediaFormat.mp3,
        DateTime(2026, 10, 30, 10),
      );
      await pumpKa7(tester);
      await tester.tap(_nav('Historique'));
      await tester.pumpAndSettle();
      expect(find.text('Tout · 2'), findsOneWidget);
      expect(find.text('Réussis · 1'), findsOneWidget);

      await tester.tap(find.text('Échoués · 1'));
      await tester.pumpAndSettle();

      expect(find.text('Tsy Ferana'), findsOneWidget);
      expect(find.text("Tsara Ny Hiran' Ny Taniko"), findsNothing);
    });

    testWidgets('finds an entry by its title, even in styled letters', (
      tester,
    ) async {
      const styled = ProbeItem(
        videoId: 'Xy7zA9bC1dE',
        title: '𝐒𝐀𝐌𝐎𝐄̈𝐋𝐀 - 𝐓𝐈𝐀𝐕𝐈𝐍𝐀',
      );
      await store.record(
        const JobSucceeded(
          PlannedDownload(
            source: Probe(title: 'Samoela', items: [styled]),
            item: styled,
            index: 1,
          ),
          '/home/me/Musique/Tiavina.mp3',
        ),
        MediaFormat.mp3,
        DateTime(2026, 10, 30, 9),
      );
      await pumpKa7(tester);
      await tester.tap(_nav('Historique'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'tiavina');
      await tester.pumpAndSettle();

      expect(find.text('𝐒𝐀𝐌𝐎𝐄̈𝐋𝐀 - 𝐓𝐈𝐀𝐕𝐈𝐍𝐀'), findsOneWidget);
    });

    testWidgets('finds an entry by its title', (tester) async {
      await pumpKa7(tester);
      await downloadHafatra(tester);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Aucun résultat.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'hafa');
      await tester.pumpAndSettle();
      expect(find.text('Hafatra'), findsOneWidget);
    });

    testWidgets('opens the folder of a file', (tester) async {
      await pumpKa7(tester);
      await downloadHafatra(tester);

      await openActions(tester, 'Hafatra');
      await tester.tap(find.text('Ouvrir le dossier'));

      expect(opened, ['/home/me/Musique']);
    });

    testWidgets('forgets an entry, so it can be downloaded again', (
      tester,
    ) async {
      await pumpKa7(tester);
      await downloadHafatra(tester);

      await openActions(tester, 'Hafatra');
      await tester.tap(find.text('Oublier'));
      await tester.pumpAndSettle();
      expect(find.text('Hafatra'), findsNothing, reason: 'gone at once');
      expect(find.text('Annuler'), findsOneWidget);
      // Done once the message is gone without « Annuler ».
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(find.text("Rien n'a encore été téléchargé."), findsOneWidget);
      expect(await store.contains('Qm7tR2vLx9A', MediaFormat.mp3), isFalse);

      await downloadHafatra(tester);
      expect(find.text('Hafatra'), findsOneWidget, reason: 'downloaded again');
    });

    testWidgets('forgets an entry slid away, unless called back', (
      tester,
    ) async {
      await pumpKa7(tester);
      await downloadHafatra(tester);

      await tester.fling(find.text('Hafatra'), const Offset(-600, 0), 1500);
      await tester.pumpAndSettle();
      expect(find.text('Hafatra'), findsNothing);
      expect(find.text('« Hafatra » oublié'), findsOneWidget);

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(find.text('Hafatra'), findsOneWidget);
      expect(await store.contains('Qm7tR2vLx9A', MediaFormat.mp3), isTrue);
    });

    testWidgets('several slid away quickly come back together', (tester) async {
      await openLibraryOfThreeForSwipes(tester);

      await tester.fling(find.text('Hafatra'), const Offset(-600, 0), 1500);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.fling(find.text('Tsara'), const Offset(-600, 0), 1500);
      await tester.pumpAndSettle();

      expect(find.text('Hafatra'), findsNothing);
      expect(find.text('Tsara'), findsNothing);
      expect(find.text('2 titres oubliés'), findsOneWidget);
      expect(
        await store.contains('Qm7tR2vLx9A', MediaFormat.mp3),
        isTrue,
        reason: 'nothing forgotten while it can be called back',
      );

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(find.text('Hafatra'), findsOneWidget);
      expect(find.text('Tsara'), findsOneWidget);
    });

    testWidgets('several slid away are forgotten once the message goes', (
      tester,
    ) async {
      await openLibraryOfThreeForSwipes(tester);

      await tester.fling(find.text('Hafatra'), const Offset(-600, 0), 1500);
      await tester.pumpAndSettle();
      await tester.fling(find.text('Tsara'), const Offset(-600, 0), 1500);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(await store.contains('Qm7tR2vLx9A', MediaFormat.mp3), isFalse);
      expect(await store.contains('Xy7zA9bC1dE', MediaFormat.mp3), isFalse);
      expect(find.text('Tsy Ferana'), findsOneWidget);
    });

    testWidgets('on desktop, forgets with a button instead of a slide', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpKa7(tester);
      await downloadHafatra(tester);

      expect(find.byType(Dismissible), findsNothing);
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await pointer.addPointer(location: Offset.zero);
      await pointer.moveTo(tester.getCenter(find.text('Hafatra')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Oublier'));
      await tester.pumpAndSettle();
      expect(find.text('Hafatra'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(await store.contains('Qm7tR2vLx9A', MediaFormat.mp3), isFalse);
      await pointer.removePointer();
      debugDefaultTargetPlatformOverride = null;
    });

    group('selection', () {
      /// Hafatra, Tsara and Tsy Ferana, already downloaded.
      Future<void> openLibraryOfThree(WidgetTester tester) async {
        for (final (source, item) in [
          (hafatraVideo, hafatraVideo.items.single),
          (_sungByErick, _sungByErick.items.single),
          (ericMananaPlaylist, ericMananaPlaylist.items[1]),
        ]) {
          final planned = PlannedDownload(source: source, item: item, index: 1);
          await store.add(item.videoId, MediaFormat.mp3);
          await store.record(
            JobSucceeded(planned, '/home/me/Musique/${item.title}.mp3'),
            MediaFormat.mp3,
            DateTime(2026, 10, 30),
          );
        }
        await pumpKa7(tester);
        await tester.tap(_nav('Historique'));
        await tester.pumpAndSettle();
      }

      Finder boxOf(String title) => find.descendant(
        of: find.widgetWithText(ListTile, title),
        matching: find.byType(Checkbox),
      );

      testWidgets('removes the chosen entries together, once confirmed', (
        tester,
      ) async {
        await openLibraryOfThree(tester);

        await tester.tap(find.text('Sélectionner'));
        await tester.pumpAndSettle();
        await tester.tap(boxOf('Hafatra'));
        await tester.tap(boxOf('Tsara'));
        await tester.pump();
        expect(find.text('2 sélectionnés'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Retirer'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Les fichiers restent'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Retirer').last);
        await tester.pumpAndSettle();

        expect(find.text('Hafatra'), findsNothing);
        expect(find.text('Tsara'), findsNothing);
        expect(find.text('Tsy Ferana'), findsOneWidget);
        expect(await store.contains('Qm7tR2vLx9A', MediaFormat.mp3), isFalse);
        expect(find.text('Sélectionner'), findsOneWidget, reason: 'done');
      });

      testWidgets('keeps everything when the removal is called off', (
        tester,
      ) async {
        await openLibraryOfThree(tester);
        await tester.tap(find.text('Sélectionner'));
        await tester.pumpAndSettle();
        await tester.tap(boxOf('Hafatra'));
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Retirer'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Annuler'));
        await tester.pumpAndSettle();

        expect(find.text('Hafatra'), findsOneWidget);
      });

      testWidgets('one box picks all, or none', (tester) async {
        await openLibraryOfThree(tester);
        await tester.tap(find.text('Sélectionner'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Tout sélectionner'));
        await tester.pump();
        expect(find.text('3 sélectionnés'), findsOneWidget);
        await tester.tap(find.text('Tout sélectionner'));
        await tester.pump();
        expect(find.text('0 sélectionné'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Retirer'),
              )
              .onPressed,
          isNull,
        );
      });

      testWidgets('a long press starts picking with that entry', (
        tester,
      ) async {
        await openLibraryOfThree(tester);

        await tester.longPress(find.text('Tsara'));
        await tester.pumpAndSettle();

        expect(find.text('1 sélectionné'), findsOneWidget);
        expect(tester.widget<Checkbox>(boxOf('Tsara')).value, isTrue);
        await tester.tap(find.byTooltip('Arrêter la sélection'));
        await tester.pumpAndSettle();
        expect(find.byType(Checkbox), findsNothing);
      });
    });

    testWidgets('updates a playlist: only its new videos are checked', (
      tester,
    ) async {
      final first = PlannedDownload(
        source: ericMananaPlaylist,
        item: ericMananaPlaylist.items.first,
        index: 1,
      );
      await store.record(
        JobSucceeded(first, '/home/me/Musique/x.mp3'),
        MediaFormat.mp3,
        DateTime(2026, 10, 1),
      );
      await store.add('aB3dE5fG7hI', MediaFormat.mp3);
      await pumpKa7(tester);
      await tester.tap(find.text('Historique'));
      await tester.pumpAndSettle();

      await openActions(tester, "Tsara Ny Hiran' Ny Taniko");
      await tester.tap(find.text('Mettre à jour la playlist'));
      await tester.pumpAndSettle();

      expect(find.byType(PreviewScreen), findsOneWidget);
      expect(find.text('Déjà là'), findsOneWidget);
      await tester.tap(find.text('Télécharger'));
      await tester.pumpAndSettle();
      expect(downloader.requests.map((r) => r.videoId), ['jK9lM1nO3pQ']);
    });

    testWidgets('keeps the actions of every row in line', (tester) async {
      PlannedDownload song(int i) => PlannedDownload(
        source: ericMananaPlaylist,
        item: ericMananaPlaylist.items[i],
        index: i + 1,
      );
      await store.record(
        JobSucceeded(song(0), '/home/me/Musique/a.mp3'),
        MediaFormat.mp3,
        DateTime(2026, 10, 1),
      );
      await store.record(
        JobFailed(song(1), FailureReason.private),
        MediaFormat.mp3,
        DateTime(2026, 10, 2),
      );
      await pumpKa7(tester);
      await tester.tap(find.text('Historique'));
      await tester.pumpAndSettle();

      final actions = find.byTooltip('Actions');
      expect(actions, findsNWidgets(2));
      expect(
        tester.getCenter(actions.at(0)).dx,
        tester.getCenter(actions.at(1)).dx,
      );
    });

    testWidgets('offers no update for a single video', (tester) async {
      await pumpKa7(tester);
      await downloadHafatra(tester);
      await openActions(tester, 'Hafatra');

      expect(find.text('Mettre à jour la playlist'), findsNothing);
    });
  });

  group('settings', () {
    Future<void> openSettings(WidgetTester tester) async {
      await tester.tap(find.text('Réglages'));
      await tester.pumpAndSettle();
    }

    testWidgets('switches the language at once and remembers it', (
      tester,
    ) async {
      await pumpKa7(tester);
      await openSettings(tester);

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsWidgets);
      expect(await store.setting('language'), 'en');
    });

    testWidgets('follows the system language when asked to', (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('de')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await store.setSetting('language', null);

      await pumpKa7(tester);

      expect(find.text('Réglages'), findsWidgets, reason: 'French fallback');
    });

    testWidgets('changes the music folder for the next downloads', (
      tester,
    ) async {
      await pumpKa7(tester);
      await openSettings(tester);
      picked = '/data/Mozika';

      await tester.scrollUntilVisible(
        find.byTooltip('Changer le dossier de la musique'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(
        find.byTooltip('Changer le dossier de la musique'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Changer le dossier de la musique'));
      await tester.pumpAndSettle();
      await download(tester, 'Qm7tR2vLx9A');

      expect(
        downloader.requests.single.destination,
        '/data/Mozika/Hafatra.mp3',
      );
      expect(await store.setting('folder.mp3'), '/data/Mozika');
    });

    testWidgets('goes back to the default music folder', (tester) async {
      await pumpKa7(tester);
      await openSettings(tester);
      final change = find.byTooltip('Changer le dossier de la musique');
      final reset = find.byTooltip('Revenir au dossier par défaut');
      await tester.scrollUntilVisible(
        change,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(change);
      await tester.pumpAndSettle();
      expect(reset, findsNothing, reason: 'already the default');

      picked = '/data/Mozika';
      await tester.tap(change);
      await tester.pumpAndSettle();
      await tester.tap(reset);
      await tester.pumpAndSettle();

      expect(reset, findsNothing);
      expect(find.text('/home/me/Musique'), findsOneWidget);
      expect(await store.setting('folder.mp3'), isNull);
      await download(tester, 'Qm7tR2vLx9A');
      expect(
        downloader.requests.single.destination,
        '/home/me/Musique/Hafatra.mp3',
      );
    });

    testWidgets('keeps the folder when the picker is closed', (tester) async {
      await pumpKa7(tester);
      await openSettings(tester);

      await tester.scrollUntilVisible(
        find.byTooltip('Changer le dossier de la musique'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(
        find.byTooltip('Changer le dossier de la musique'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Changer le dossier de la musique'));
      await tester.pumpAndSettle();

      expect(find.text('/home/me/Musique'), findsOneWidget);
    });
  });

  group('share', () {
    testWidgets('opens Add with the shared link, ready to preview', (
      tester,
    ) async {
      final shared = StreamController<String>();
      addTearDown(shared.close);
      await pumpKa7(tester, shared: shared.stream);
      await tester.tap(find.text('Historique'));
      await tester.pumpAndSettle();

      shared.add('Me at the zoo https://youtu.be/Qm7tR2vLx9A?si=abc');
      await tester.pumpAndSettle();

      expect(find.byType(AddLinksScreen), findsOneWidget);
      expect(find.text('1 entrée reconnue'), findsOneWidget);
      await tester.tap(find.text("Voir l'aperçu"));
      await tester.pumpAndSettle();
      expect(find.text('Hafatra'), findsWidgets);
    });

    testWidgets('adds a second shared link below the first', (tester) async {
      final shared = StreamController<String>();
      addTearDown(shared.close);
      await pumpKa7(tester, shared: shared.stream);

      shared
        ..add('https://youtu.be/Qm7tR2vLx9A')
        ..add('PLe7rK2mErickManana01');
      await tester.pumpAndSettle();

      expect(find.text('2 entrées reconnues'), findsOneWidget);
    });
  });

  group('download settings', () {
    Future<void> openSettings(WidgetTester tester) async {
      await tester.tap(find.text('Réglages'));
      await tester.pumpAndSettle();
    }

    testWidgets('downloads one video at a time when asked to', (tester) async {
      await pumpKa7(tester);
      await openSettings(tester);

      await tester.ensureVisible(find.text('1').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('1').first);
      await tester.pumpAndSettle();
      await download(tester, 'PLe7rK2mErickManana01');

      expect(downloader.requests.map((r) => r.videoId), ['aB3dE5fG7hI']);
      downloader.finish('aB3dE5fG7hI');
      await tester.pumpAndSettle();
      expect(downloader.requests, hasLength(2));
      expect(await store.setting('downloads.concurrency'), '1');
    });

    testWidgets('tells which version of Ka7 runs', (tester) async {
      await pumpKa7(tester, appVersion: '0.3.0');
      await openSettings(tester);
      await tester.scrollUntilVisible(
        find.text('Version 0.3.0'),
        200,
        scrollable: find.byType(Scrollable).last,
      );

      expect(find.text('À propos'), findsOneWidget);
      expect(find.text('Version 0.3.0'), findsOneWidget);
    });

    testWidgets('opens the about page: maker, version, no tools named', (
      tester,
    ) async {
      await pumpKa7(tester, appVersion: '0.3.1');
      await openSettings(tester);
      await tester.scrollUntilVisible(
        find.text('Version 0.3.1'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining('yt-dlp'), findsNothing);
      expect(find.textContaining('ffmpeg'), findsNothing);

      await tester.ensureVisible(find.text('Version 0.3.1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Version 0.3.1'));
      await tester.pumpAndSettle();

      expect(find.text('À propos de Ka7'), findsOneWidget);
      expect(find.text('Version 0.3.1'), findsOneWidget);
      expect(find.textContaining('yt-dlp'), findsNothing);
      expect(find.textContaining('ffmpeg'), findsNothing);
      // The sidebar or the tabs stay: the page opens inside Settings.
      expect(find.text('Historique'), findsWidgets);

      expect(find.text('Page du projet'), findsNothing);
      expect(find.textContaining('Ka7 transforme'), findsOneWidget);
      expect(find.text('Ce que fait Ka7'), findsOneWidget);
      final features = [
        'Ajoute de toutes les façons',
        "Vérifie avant de télécharger",
        'Choisis le format et la qualité',
        'Des fichiers propres et rangés',
        'Suis la file',
        "Retrouve tout dans l'Historique",
        'Suis tes playlists et tes chaînes',
      ];
      for (final feature in features) {
        await tester.scrollUntilVisible(
          find.text(feature),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text(feature), findsOneWidget);
      }
      await tester.scrollUntilVisible(
        find.text('Développé par Rakoto Ketrika'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Développé par Rakoto Ketrika'), findsOneWidget);
      expect(find.textContaining('yt-dlp'), findsNothing);
      expect(find.textContaining('ffmpeg'), findsNothing);

      await tester.scrollUntilVisible(
        find.byType(BackButton),
        -200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('À propos de Ka7'), findsNothing);
      expect(find.text('Version 0.3.1'), findsOneWidget);
    });
    testWidgets('says when it is a development build', (tester) async {
      await pumpKa7(tester);
      await openSettings(tester);
      await tester.scrollUntilVisible(
        find.text('Version de développement'),
        200,
        scrollable: find.byType(Scrollable).last,
      );

      expect(find.text('Version de développement'), findsOneWidget);
    });

    testWidgets('downloads in the default quality chosen here', (tester) async {
      await pumpKa7(tester);
      await openSettings(tester);
      await tester.scrollUntilVisible(
        find.text('320 kbit/s'),
        200,
        scrollable: find.byType(Scrollable).last,
      );

      await tester.tap(find.text('320 kbit/s'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('720p'));
      await tester.pumpAndSettle();

      expect(await store.setting('quality.audio'), 'kbps320');
      expect(await store.setting('quality.video'), 'p720');
      await download(tester, 'Qm7tR2vLx9A');
      expect(downloader.requests.single.quality.audio, AudioQuality.kbps320);
      expect(downloader.requests.single.quality.video, VideoQuality.p720);
    });

    testWidgets('explains what a YouTube mix is', (tester) async {
      await pumpKa7(tester);
      await openSettings(tester);

      expect(
        find.textContaining('playlist sans fin que YouTube compose'),
        findsOneWidget,
      );
    });

    testWidgets('switches the theme at once and remembers it', (tester) async {
      await pumpKa7(tester);
      await openSettings(tester);
      ThemeMode mode() =>
          tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
      expect(mode(), ThemeMode.system);

      await tester.tap(find.text('Sombre'));
      await tester.pumpAndSettle();

      expect(mode(), ThemeMode.dark);
      expect(await store.setting('theme'), 'dark');
    });

    testWidgets('files by artist unless told otherwise', (tester) async {
      await pumpKa7(tester);

      await download(tester, 'Xy7zA9bC1dE');

      expect(
        downloader.requests.single.destination,
        '/home/me/Musique/Erick Manana/Tsara.mp3',
      );
    });

    testWidgets('files by playlist when asked to', (tester) async {
      await pumpKa7(tester);
      await openSettings(tester);

      expect(
        find.textContaining('chaîne YouTube qui a publié'),
        findsOneWidget,
      );
      await tester.tap(find.text('Par playlist'));
      await tester.pumpAndSettle();
      await download(tester, 'Xy7zA9bC1dE');

      expect(
        downloader.requests.single.destination,
        '/home/me/Musique/Tsara.mp3',
      );
      expect(await store.setting('folders.layout'), 'playlist');
    });

    testWidgets('downloads two at a time by default', (tester) async {
      await pumpKa7(tester);

      await download(tester, 'PLe7rK2mErickManana01');

      expect(downloader.requests, hasLength(2));
    });

    testWidgets('reads as many videos of a mix as chosen', (tester) async {
      late AppSettings seen;
      await pumpKa7(tester, onEngines: (settings) => seen = settings);
      await openSettings(tester);

      await tester.ensureVisible(find.text('100'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('100'));
      await tester.pumpAndSettle();

      expect(seen.mixLimit, 100);
      expect(await store.setting('mix.limit'), '100');
      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'RDHb8sJ1kP0wE');
      await tester.pump();
      expect(find.text('Mix · 100 max'), findsOneWidget);
    });
  });

  group('subscriptions', () {
    Future<void> openPreview(WidgetTester tester, String links) async {
      await tester.enterText(find.byType(TextField), links);
      await tester.pump();
      await tester.tap(find.text("Voir l'aperçu"));
      await tester.pumpAndSettle();
    }

    testWidgets('follows a playlist from its preview, stops in Settings', (
      tester,
    ) async {
      await pumpKa7(tester);
      await openPreview(tester, 'PLe7rK2mErickManana01');

      await tester.tap(find.text('Suivre'));
      await tester.pumpAndSettle();

      expect(find.text('Suivi'), findsOneWidget);
      expect(
        (await store.subscriptions()).single.title,
        'Erick Manana · Sélection',
      );
      await tester.tap(find.text('Réglages'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('Ne plus suivre'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Erick Manana · Sélection'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Ne plus suivre'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ne plus suivre'));
      await tester.pumpAndSettle();
      expect(await store.subscriptions(), isEmpty);
      expect(find.text('Erick Manana · Sélection'), findsNothing);
    });

    testWidgets('offers no following for a single video', (tester) async {
      await pumpKa7(tester);
      await openPreview(tester, 'Qm7tR2vLx9A');

      expect(find.text('Suivre'), findsNothing);
    });

    testWidgets('offers the new videos of what is followed, at launch', (
      tester,
    ) async {
      await store.follow('PLe7rK2mErickManana01', 'Erick Manana · Sélection');
      await store.add('aB3dE5fG7hI', MediaFormat.mp3);
      await pumpKa7(tester);

      expect(find.text('Nouveautés'), findsOneWidget);
      expect(
        find.text('1 nouveau titre · Erick Manana · Sélection'),
        findsOneWidget,
      );
      await tester.tap(find.text('Voir'));
      await tester.pumpAndSettle();

      expect(find.byType(PreviewScreen), findsOneWidget);
      expect(find.text('Déjà là'), findsOneWidget);
      await tester.tap(find.text('Télécharger'));
      await tester.pumpAndSettle();
      expect(downloader.requests.map((r) => r.videoId), ['jK9lM1nO3pQ']);
    });

    testWidgets('reads the followed at most once a day', (tester) async {
      await store.follow('PLe7rK2mErickManana01', 'Erick Manana · Sélection');
      await store.setSetting(
        'news.checked',
        DateTime(2026, 10, 30, 9).toUtc().toIso8601String(),
      );
      await pumpKa7(tester);

      expect(find.text('Nouveautés'), findsNothing);
    });

    testWidgets('reads them again the next day, and notes when', (
      tester,
    ) async {
      await store.follow('PLe7rK2mErickManana01', 'Erick Manana · Sélection');
      await store.setSetting(
        'news.checked',
        DateTime(2026, 10, 29, 9).toUtc().toIso8601String(),
      );
      await pumpKa7(tester);

      expect(find.text('Nouveautés'), findsOneWidget);
      expect(
        DateTime.parse(
          (await store.setting('news.checked'))!,
        ).isAtSameMomentAs(DateTime(2026, 10, 30, 14, 5)),
        isTrue,
      );
    });

    testWidgets('says nothing when the followed have nothing new', (
      tester,
    ) async {
      await store.follow('PLe7rK2mErickManana01', 'Erick Manana · Sélection');
      await store.add('aB3dE5fG7hI', MediaFormat.mp3);
      await store.add('jK9lM1nO3pQ', MediaFormat.mp3);
      await pumpKa7(tester);

      expect(find.text('Nouveautés'), findsNothing);
    });
  });

  group('new version', () {
    const next = AppRelease(
      version: '0.3.0',
      url: 'https://github.com/jmRakoto/ka7/releases/tag/v0.3.0',
    );

    testWidgets('offers a newer Ka7 and opens its page', (tester) async {
      final opened = <String>[];
      await pumpKa7(
        tester,
        appVersion: '0.2.0',
        latestRelease: () async => next,
        openUrl: opened.add,
      );

      expect(find.text('Ka7 0.3.0 est disponible'), findsOneWidget);
      expect(find.text('Tu as la 0.2.0.'), findsOneWidget);
      await tester.tap(find.text('Télécharger la mise à jour'));
      await tester.pumpAndSettle();

      expect(opened, [next.url]);
    });

    testWidgets('says nothing when Ka7 is up to date', (tester) async {
      await pumpKa7(
        tester,
        appVersion: '0.3.0',
        latestRelease: () async => next,
      );

      expect(find.textContaining('est disponible'), findsNothing);
    });

    testWidgets('later hides it until a newer one comes out', (tester) async {
      await pumpKa7(
        tester,
        appVersion: '0.2.0',
        latestRelease: () async => next,
      );

      await tester.tap(find.byTooltip('Plus tard'));
      await tester.pumpAndSettle();

      expect(find.textContaining('est disponible'), findsNothing);
      expect(await store.setting('update.dismissed'), '0.3.0');
    });

    testWidgets('asks GitHub at most once a day, remembers the answer', (
      tester,
    ) async {
      var asked = 0;
      await store.setSetting(
        'update.checked',
        DateTime(2026, 10, 30, 9).toUtc().toIso8601String(),
      );
      await store.setSetting('update.latest', '0.3.0');
      await store.setSetting('update.url', next.url);
      await pumpKa7(
        tester,
        appVersion: '0.2.0',
        latestRelease: () async {
          asked++;
          return next;
        },
      );

      expect(asked, 0);
      expect(find.text('Ka7 0.3.0 est disponible'), findsOneWidget);
    });

    testWidgets('stays quiet when GitHub cannot be reached', (tester) async {
      await pumpKa7(
        tester,
        appVersion: '0.2.0',
        latestRelease: () async => throw const SocketException('offline'),
      );

      expect(find.textContaining('est disponible'), findsNothing);
    });

    testWidgets('a store build never asks GitHub', (tester) async {
      var asked = 0;
      await pumpKa7(
        tester,
        appVersion: '0.2.0',
        distribution: Distribution.store,
        latestRelease: () async {
          asked++;
          return next;
        },
      );

      expect(asked, 0);
      expect(find.textContaining('est disponible'), findsNothing);
      expect(await store.setting('update.checked'), isNull);
    });

    testWidgets('a store build ignores an update found before', (tester) async {
      await store.setSetting(
        'update.checked',
        DateTime(2026, 10, 30, 9).toUtc().toIso8601String(),
      );
      await store.setSetting('update.latest', '0.3.0');
      await store.setSetting('update.url', next.url);
      await pumpKa7(
        tester,
        appVersion: '0.2.0',
        distribution: Distribution.store,
        latestRelease: () async => next,
      );

      expect(find.textContaining('est disponible'), findsNothing);
    });
  });

  group('end notification', () {
    tearDown(
      () => TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );

    testWidgets('tells the system once downloads end in the background', (
      tester,
    ) async {
      final notifier = _FakeNotifier();
      await pumpKa7(tester, notifier: notifier);
      await download(tester, 'PLe7rK2mErickManana01');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);

      downloader.finish('aB3dE5fG7hI');
      await tester.pumpAndSettle();
      expect(notifier.log, isEmpty);
      downloader.fail('jK9lM1nO3pQ', FailureReason.private);
      await tester.pumpAndSettle();

      expect(notifier.log, ['Téléchargements terminés | 1 réussi · 1 échoué']);
    });

    testWidgets('stays quiet while the app is in front', (tester) async {
      final notifier = _FakeNotifier();
      await pumpKa7(tester, notifier: notifier);
      await download(tester, 'Qm7tR2vLx9A');

      downloader.finish('Qm7tR2vLx9A');
      await tester.pumpAndSettle();

      expect(notifier.log, isEmpty);
    });
  });

  group('interrupted queue', () {
    List<String> ids(List<PendingDownload> pending) => [
      for (final p in pending) p.download.item.videoId,
    ];

    /// The two playable songs of the playlist, queued by a previous launch.
    Future<void> interrupted() => store.keepPending(
      [
        for (final (i, item) in ericMananaPlaylist.items.take(2).indexed)
          PlannedDownload(source: ericMananaPlaylist, item: item, index: i + 1),
      ],
      MediaFormat.mp3,
      '/data/Mozika',
      quality: const Quality(
        audio: AudioQuality.kbps320,
        video: VideoQuality.p1080,
      ),
    );

    testWidgets('keeps queued videos until they end, to resume them later', (
      tester,
    ) async {
      await pumpKa7(tester);

      await download(tester, 'PLe7rK2mErickManana01');
      expect(ids(await store.pending()), ['aB3dE5fG7hI', 'jK9lM1nO3pQ']);

      downloader.finish('aB3dE5fG7hI');
      await tester.pumpAndSettle();
      expect(ids(await store.pending()), ['jK9lM1nO3pQ']);

      downloader.fail('jK9lM1nO3pQ', FailureReason.network);
      await tester.pumpAndSettle();
      expect(await store.pending(), isEmpty);
    });

    testWidgets('leaves nothing to resume once the user cancels all', (
      tester,
    ) async {
      await pumpKa7(tester);
      await download(tester, 'PLe7rK2mErickManana01');

      await tester.tap(find.text('Tout annuler'));
      await tester.pumpAndSettle();

      expect(await store.pending(), isEmpty);
    });

    testWidgets('opens on the queue and offers to resume', (tester) async {
      await interrupted();

      await pumpKa7(tester);

      expect(find.text('File interrompue'), findsOneWidget);
      expect(
        find.text("2 titres n'ont pas fini la dernière fois."),
        findsOneWidget,
      );
      expect(downloader.requests, isEmpty);
    });

    testWidgets('resumes into the folder they were queued to', (tester) async {
      await interrupted();
      await pumpKa7(tester);

      await tester.tap(find.text('Reprendre'));
      await tester.pumpAndSettle();

      expect(find.text('File interrompue'), findsNothing);
      expect(downloader.requests.map((r) => r.destination), [
        "/data/Mozika/Erick Manana · Sélection/01 - Tsara Ny Hiran' Ny Taniko.mp3",
        '/data/Mozika/Erick Manana · Sélection/02 - Tsy Ferana.mp3',
      ]);
      expect(ids(await store.pending()), ['aB3dE5fG7hI', 'jK9lM1nO3pQ']);
      expect(
        downloader.requests.map((r) => r.quality.audio),
        everyElement(AudioQuality.kbps320),
        reason: 'the quality they were queued in',
      );
    });

    testWidgets('discards into the history as cancelled', (tester) async {
      await interrupted();
      await pumpKa7(tester);

      await tester.tap(find.text('Abandonner'));
      await tester.pumpAndSettle();

      expect(find.text('File interrompue'), findsNothing);
      expect(downloader.requests, isEmpty);
      expect(await store.pending(), isEmpty);
      expect((await store.history()).map((h) => h.status), [
        HistoryStatus.cancelled,
        HistoryStatus.cancelled,
      ]);
    });
  });

  group('drop', () {
    /// What GTK sends while something is dragged over, then dropped on, the
    /// middle of the window.
    Future<void> native(WidgetTester tester, String method, [String? text]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'desktop_drop',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(method, switch (method) {
              'performOperation_linux' => [
                text,
                [640.0, 450.0],
              ],
              'updated' => [640.0, 450.0],
              _ => null,
            }),
          ),
          (_) {},
        );

    Future<void> drop(WidgetTester tester, String text) async {
      await native(tester, 'updated');
      await native(tester, 'performOperation_linux', text);
      await tester.pumpAndSettle();
    }

    testWidgets('adds dropped links to Add, below what is there', (
      tester,
    ) async {
      await pumpKa7(tester, acceptDrops: true);
      await tester.enterText(find.byType(TextField), 'Qm7tR2vLx9A');

      await drop(tester, 'https://youtu.be/aB3dE5fG7hI\nPLe7rK2mErickManana01');

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Qm7tR2vLx9A\nhttps://youtu.be/aB3dE5fG7hI\nPLe7rK2mErickManana01',
      );
      expect(find.text('3 entrées reconnues'), findsOneWidget);
    });

    testWidgets('goes back to Add from any section', (tester) async {
      await pumpKa7(tester, acceptDrops: true);
      await tester.tap(find.text('Historique'));
      await tester.pumpAndSettle();

      await drop(tester, 'Qm7tR2vLx9A');

      expect(find.byType(AddLinksScreen), findsOneWidget);
      expect(find.text('1 entrée reconnue'), findsOneWidget);
    });

    testWidgets('says where to let go while something is dragged over', (
      tester,
    ) async {
      await pumpKa7(tester, acceptDrops: true);

      await native(tester, 'updated');
      await tester.pump();
      expect(find.text('Dépose tes liens ou un fichier .txt'), findsOneWidget);

      await native(tester, 'exited');
      await tester.pump();
      expect(find.text('Dépose tes liens ou un fichier .txt'), findsNothing);
    });
  });

  group('screen off', () {
    testWidgets('keeps the app alive while downloads run, then lets go', (
      tester,
    ) async {
      final background = _FakeBackground();
      await pumpKa7(tester, background: background);

      await download(tester, 'PLe7rK2mErickManana01');
      expect(background.log.last, 'keep Téléchargement · 0/2');

      downloader.finish('aB3dE5fG7hI');
      await tester.pumpAndSettle();
      expect(background.log.last, 'keep Téléchargement · 1/2');

      downloader.finish('jK9lM1nO3pQ');
      await tester.pumpAndSettle();
      expect(background.log.last, 'release');
    });
  });

  group('mobile', () {
    testWidgets('opens at once when the engine is built in', (tester) async {
      await pumpKa7(tester, builtInEngine: true, size: const Size(400, 800));

      expect(find.byType(AddLinksScreen), findsOneWidget);
    });

    testWidgets('downloads in the formats the engine can make', (tester) async {
      await pumpKa7(
        tester,
        builtInEngine: true,
        formats: const [MediaFormat.m4a, MediaFormat.mp4],
      );

      await download(tester, 'Qm7tR2vLx9A');

      expect(
        downloader.requests.single.destination,
        '/home/me/Musique/Hafatra.m4a',
      );
    });

    testWidgets('shows the folder the system files music in', (tester) async {
      await pumpKa7(
        tester,
        builtInEngine: true,
        canPickFolders: false,
        formats: const [MediaFormat.m4a, MediaFormat.mp4],
        shownFolder: (format) =>
            format == MediaFormat.mp4 ? 'Movies/Ka7' : 'Music/Ka7',
      );

      await download(tester, 'Qm7tR2vLx9A');

      expect(find.text("M4A · d'origine · Music/Ka7"), findsOneWidget);
      expect(find.textContaining('/home/me/Musique'), findsNothing);
    });

    group('chosen folder', () {
      Destination? chosen;
      Future<void> pumpPhone(WidgetTester tester) => pumpKa7(
        tester,
        builtInEngine: true,
        canPickFolders: false,
        formats: const [MediaFormat.m4a, MediaFormat.mp4],
        shownFolder: (format) =>
            format == MediaFormat.mp4 ? 'Movies/Ka7' : 'Music/Ka7',
        pickDestination: () async => chosen,
      );
      Future<void> scrollToMusic(WidgetTester tester) async {
        await tester.tap(_nav('Réglages'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byTooltip('Changer le dossier de la musique'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.ensureVisible(
          find.byTooltip('Changer le dossier de la musique'),
        );
        await tester.pumpAndSettle();
      }

      setUp(() => chosen = null);

      testWidgets('files music where the user chose, and says so', (
        tester,
      ) async {
        chosen = (uri: 'content://tree/1234%3AMozika', label: 'SD/Mozika');
        await pumpPhone(tester);
        await scrollToMusic(tester);
        expect(find.text('Music/Ka7'), findsOneWidget, reason: 'default');

        await tester.tap(find.byTooltip('Changer le dossier de la musique'));
        await tester.pumpAndSettle();

        expect(find.text('SD/Mozika'), findsOneWidget);
        expect(
          await store.setting('destination.mp3'),
          'content://tree/1234%3AMozika',
        );
        await download(tester, 'Qm7tR2vLx9A');
        expect(find.text("M4A · d'origine · SD/Mozika"), findsOneWidget);
      });

      testWidgets('keeps the folder when the picker is closed', (tester) async {
        await pumpPhone(tester);
        await scrollToMusic(tester);

        await tester.tap(find.byTooltip('Changer le dossier de la musique'));
        await tester.pumpAndSettle();

        expect(find.text('Music/Ka7'), findsOneWidget);
        expect(await store.setting('destination.mp3'), isNull);
      });

      testWidgets('goes back to the default folder', (tester) async {
        await store.setSetting('destination.mp3', 'content://tree/x');
        await store.setSetting('destination.mp3.label', 'SD/Mozika');
        await pumpPhone(tester);
        await scrollToMusic(tester);
        expect(find.text('SD/Mozika'), findsOneWidget);

        await tester.tap(find.byTooltip('Revenir au dossier par défaut').first);
        await tester.pumpAndSettle();

        expect(find.text('Music/Ka7'), findsOneWidget);
        expect(await store.setting('destination.mp3'), isNull);
      });
    });

    testWidgets('hides the folder settings where the system files music', (
      tester,
    ) async {
      await pumpKa7(tester, canPickFolders: false);

      await tester.tap(find.text('Réglages'));
      await tester.pumpAndSettle();

      expect(find.text('Langue'), findsOneWidget);
      expect(find.text('Dossier de la musique (MP3)'), findsNothing);
    });

    testWidgets('offers no folder to open where the system cannot', (
      tester,
    ) async {
      await pumpKa7(tester, canOpenFolders: false);
      await download(tester, 'Qm7tR2vLx9A');
      downloader.finish('Qm7tR2vLx9A');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Historique'));
      await tester.pumpAndSettle();

      expect(find.text('Hafatra'), findsWidgets);
      await tester.tap(find.byTooltip('Actions'));
      await tester.pumpAndSettle();
      expect(find.text('Ouvrir le dossier'), findsNothing);
    });
  });

  testWidgets('asks to install missing tools before anything else', (
    tester,
  ) async {
    await pumpKa7(tester, setup: FakeEngineSetup(missing: {EngineTool.ffmpeg}));

    expect(find.text('Une dernière étape'), findsOneWidget);
    expect(find.byType(AddLinksScreen), findsNothing);
  });

  group('player', () {
    const song = ProbeItem(videoId: 'aB3dE5fG7hI', title: 'Tsy Ferana');
    late FakeMediaBackend backend;

    setUp(() async {
      backend = FakeMediaBackend();
      await store.record(
        JobSucceeded(
          const PlannedDownload(source: hafatraVideo, item: song, index: 1),
          '/home/me/Musique/Tsy Ferana.mp3',
        ),
        MediaFormat.mp3,
        DateTime(2026, 10, 30, 9),
      );
    });

    testWidgets('plays a downloaded file from the Musique section', (
      tester,
    ) async {
      await pumpKa7(tester, mediaBackend: () => backend);
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tsy Ferana'));
      await tester.pumpAndSettle();

      expect(backend.opened, ['/home/me/Musique/Tsy Ferana.mp3']);
      // The mini player, over every section.
      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Fermer le lecteur'), findsOneWidget);
    });

    testWidgets('phone held sideways while playing: Réglages still reachable '
        '(KA-4)', (tester) async {
      await pumpKa7(
        tester,
        mediaBackend: () => backend,
        size: const Size(780, 360),
      );
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tsy Ferana'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Fermer le lecteur'), findsOneWidget);

      await tester.dragUntilVisible(
        _nav('Réglages'),
        find.byType(NavigationRail),
        const Offset(0, -80),
      );
      await tester.tap(_nav('Réglages'));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the mini player opens the whole player', (tester) async {
      await pumpKa7(tester, mediaBackend: () => backend);
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tsy Ferana'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Ouvrir le lecteur'));
      await tester.pumpAndSettle();

      expect(find.text('En cours de lecture'), findsOneWidget);
      expect(find.byTooltip('Avancer de 10 s'), findsOneWidget);
    });

    testWidgets('a playlist opens beside the sidebar', (tester) async {
      await store.createPlaylist('Soirée');
      await pumpKa7(tester, mediaBackend: () => backend);
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Listes · 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Soirée'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Actions de la liste'), findsOneWidget);
      expect(_nav('Musique'), findsOneWidget);
    });

    testWidgets('the Library is the history only, no play buttons', (
      tester,
    ) async {
      await pumpKa7(tester, mediaBackend: () => backend);
      await tester.tap(_nav('Historique'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tsy Ferana'));
      await tester.pumpAndSettle();

      expect(find.text('Tout lire'), findsNothing);
      expect(backend.opened, isEmpty);
    });

    testWidgets('the preview offers to listen first', (tester) async {
      await pumpKa7(tester, mediaBackend: () => backend);
      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'PLe7rK2mErickManana01');
      await tester.pump();
      await tester.tap(find.text("Voir l'aperçu"));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Écouter avant de télécharger'), findsWidgets);
    });

    testWidgets('▶ in the preview uses the address asked ahead', (
      tester,
    ) async {
      final streams = _Streams(_extractor);
      await pumpKa7(tester, mediaBackend: () => backend, extractor: streams);
      await tester.tap(_nav('Ajouter'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'PLe7rK2mErickManana01');
      await tester.pump();
      await tester.tap(find.text("Voir l'aperçu"));
      await tester.pumpAndSettle();
      // Both available titles, asked as soon as they show.
      expect(streams.asked, ['aB3dE5fG7hI', 'jK9lM1nO3pQ']);

      await tester.tap(find.byTooltip('Écouter avant de télécharger').first);
      await tester.pumpAndSettle();

      expect(backend.opened, ['https://stream/aB3dE5fG7hI']);
      expect(streams.asked, hasLength(2));
    });

    for (final (name, size) in [
      ('desktop', const Size(1280, 900)),
      ('phone', const Size(400, 860)),
    ]) {
      testWidgets('a message shows above the mini player ($name)', (
        tester,
      ) async {
        await pumpKa7(tester, mediaBackend: () => backend, size: size);
        await tester.tap(_nav('Musique'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tsy Ferana'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ajouter à une liste…'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nouvelle liste'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'Soirée');
        await tester.tap(find.text('Créer'));
        await tester.pumpAndSettle();

        final message = tester.getRect(find.byType(SnackBar));
        final player = tester.getRect(find.byTooltip('Fermer le lecteur'));
        expect(message.bottom, lessThanOrEqualTo(player.top));
      });
    }

    testWidgets('plays a folder picked as a list, FLAC included', (
      tester,
    ) async {
      final checked = <String>[];
      Future<void> pumpFolder(WidgetTester tester) => pumpKa7(
        tester,
        mediaBackend: () => backend,
        fileExists: (path, _) async {
          checked.add(path);
          return true;
        },
        pickMediaFolder: (_) async =>
            (folder: '/home/me/Mahaleo', label: 'Mahaleo'),
        listMediaFolder: (folder) async => const [
          MediaFile(
            path: '/home/me/Mahaleo/1 Bonga.flac',
            name: '1 Bonga.flac',
          ),
        ],
      );
      await pumpFolder(tester);
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Listes ·'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ajouter un dossier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mahaleo').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Tout lire'));
      await tester.pumpAndSettle();

      expect(backend.opened, ['/home/me/Mahaleo/1 Bonga.flac']);
    });

    Future<String?> pickerOpensOn(WidgetTester tester) async {
      String? from;
      await pumpKa7(
        tester,
        mediaBackend: () => backend,
        pickMediaFolder: (start) async {
          from = start;
          return null;
        },
        listMediaFolder: (_) async => const [],
      );
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Listes ·'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajouter un dossier'));
      await tester.pumpAndSettle();
      return from;
    }

    testWidgets('the folder picker opens on the music folder of Settings', (
      tester,
    ) async {
      expect(await pickerOpensOn(tester), '/home/me/Musique');
    });

    testWidgets('…on the one chosen in Settings', (tester) async {
      await store.setSetting('folder.mp3', '/music/k7');

      expect(await pickerOpensOn(tester), '/music/k7');
    });

    testWidgets('…on the Android destination when one is chosen', (
      tester,
    ) async {
      await store.setSetting('destination.mp3', 'content://tree/primary%3AK7');
      await store.setSetting('destination.mp3.label', 'K7');

      expect(await pickerOpensOn(tester), 'content://tree/primary%3AK7');
    });

    testWidgets('a song heard 30 s counts as a listen in the store', (
      tester,
    ) async {
      await pumpKa7(tester, mediaBackend: () => backend);
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tsy Ferana'));
      await tester.pumpAndSettle();

      backend.lasts(const Duration(minutes: 4));
      for (var s = 1; s <= 31; s++) {
        backend.at(Duration(seconds: s));
      }
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();

      expect(await store.mostPlayed(), [const PlayCount('aB3dE5fG7hI', 1)]);
    });

    testWidgets('a library song plays from its own address', (tester) async {
      final handed = <PlayerController>[];
      await pumpKa7(
        tester,
        mediaBackend: () => backend,
        // Ka7's downloads only: a library address is not one of them.
        locateFile: (path, format) async => null,
        onPlayer: (player, _) => handed.add(player),
      );
      await handed.single.playAll([
        Track.ofLibrary(
          LibraryTrack(
            id: '42',
            title: 'Ravorona',
            format: 'mp3',
            location: 'content://media/external/audio/media/42',
            added: DateTime.utc(2026, 12, 3),
          ),
        ),
      ]);
      await tester.pumpAndSettle();

      expect(backend.opened, ['content://media/external/audio/media/42']);
    });

    testWidgets('hands the player to the system once (Android notification)', (
      tester,
    ) async {
      final handed = <PlayerController>[];
      await pumpKa7(
        tester,
        mediaBackend: () => backend,
        onPlayer: (player, _) => handed.add(player),
      );
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tsy Ferana'));
      await tester.pumpAndSettle();

      expect(handed, hasLength(1));
      expect(handed.single.current?.title, 'Tsy Ferana');
    });

    testWidgets('a download does not stop the music, nor the music it', (
      tester,
    ) async {
      late PlayerController player;
      await pumpKa7(
        tester,
        mediaBackend: () => backend,
        onPlayer: (handed, _) => player = handed,
      );
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tsy Ferana'));
      await tester.pumpAndSettle();
      final played = [...backend.calls];

      // A playlist downloaded while the song plays.
      await download(tester, 'PLe7rK2mErickManana01');
      downloader.progress('aB3dE5fG7hI', 0.5);
      await tester.pumpAndSettle();
      expect(backend.isPlaying, isTrue);
      // The music is paused, then played again, during the download.
      await player.toggle();
      await player.toggle();
      downloader
        ..finish('aB3dE5fG7hI')
        ..finish('jK9lM1nO3pQ');
      await tester.pumpAndSettle();

      expect(find.textContaining('2 réussis'), findsWidgets);
      expect(backend.isPlaying, isTrue);
      // Nothing but the user's own pause and play reached the player.
      expect(backend.calls, [...played, 'pause', 'play']);
    });

    testWidgets('plays a download from where Android moved it', (tester) async {
      await pumpKa7(
        tester,
        mediaBackend: () => backend,
        locateFile: (path, format) async =>
            'content://media/external/audio/media/28681',
      );
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tsy Ferana'));
      await tester.pumpAndSettle();

      expect(backend.opened, ['content://media/external/audio/media/28681']);
    });

    testWidgets('no player, nothing handed to the system', (tester) async {
      final handed = <PlayerController>[];
      await pumpKa7(tester, onPlayer: (player, _) => handed.add(player));

      expect(handed, isEmpty);
    });

    testWidgets("Musique shows the device's music (KA-23)", (tester) async {
      await pumpKa7(
        tester,
        mediaBackend: () => backend,
        librarySource: FakeLibrarySource(
          library: [
            LibraryTrack(
              id: '42',
              title: 'Iarivo',
              artist: 'Dama',
              format: 'flac',
              location: 'content://media/42',
              added: DateTime(2026, 12, 1),
            ),
          ],
        ),
      );
      await tester.tap(_nav('Musique'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Iarivo'));
      await tester.pumpAndSettle();

      expect(backend.opened, ['content://media/42']);
    });

    testWidgets(
      '« Modifier les infos » writes with the app\'s writer (KA-30)',
      (tester) async {
        final writer = FakeTagWriter();
        await pumpKa7(
          tester,
          mediaBackend: () => backend,
          tagWriter: writer,
          librarySource: FakeLibrarySource(
            library: [
              LibraryTrack(
                id: '42',
                title: 'Iarivo',
                artist: 'Dama',
                format: 'flac',
                location: 'content://media/42',
                added: DateTime(2026, 12, 1),
              ),
            ],
          ),
        );
        await tester.tap(_nav('Musique'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Actions').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Modifier les infos'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Titre'),
          'Iarivo (live)',
        );
        await tester.tap(find.text('Enregistrer'));
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        expect(writer.writes.single.$2.title, 'Iarivo (live)');
        expect(find.text('Iarivo (live)'), findsOneWidget);
      },
    );

    testWidgets('desktop Settings: the music folders read (KA-24)', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpKa7(tester, mediaBackend: () => backend);

      await tester.tap(_nav('Réglages'));
      await tester.pumpAndSettle();

      // The Musique card, near the top (Dossiers is built further down).
      expect(find.text('/home/me/Musique'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.text('Ajouter un dossier'),
        ),
        findsOneWidget,
      );
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('no player, no Musique section', (tester) async {
      await pumpKa7(tester);

      expect(_nav('Musique'), findsNothing);
      expect(_nav('Réglages'), findsOneWidget);
    });
  });
}

final class _FakeBackground implements BackgroundWork {
  final log = <String>[];

  @override
  void keep({required String title, required int done, required int total}) =>
      log.add('keep $title · $done/$total');

  @override
  void release() => log.add('release');
}

class _FakeNotifier implements RunNotifier {
  final log = <String>[];

  @override
  void finished({required String title, required String body}) =>
      log.add('$title | $body');
}

/// Reads like [_extractor], and gives stream addresses.
class _Streams implements Extractor, StreamUrls {
  _Streams(this.links);

  final Extractor links;
  final asked = <String>[];

  @override
  String get name => 'streams';

  @override
  Future<Probe> probe(MediaEntry entry) => links.probe(entry);

  @override
  Future<String> streamUrl(String videoId, {required bool video}) async {
    asked.add(videoId);
    return 'https://stream/$videoId';
  }
}

/// A section in the sidebar or the bottom bar, not a title that says the same.
Finder _nav(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is NavigationRail || w is NavigationBar),
  matching: find.text(label),
);

/// Songs of the device that come when [read] completes.
class _LateSource implements LibrarySource {
  final read = Completer<List<LibraryTrack>>();

  @override
  Future<LibraryAccess> access() async => LibraryAccess.granted;

  @override
  Future<LibraryAccess> requestAccess() async => LibraryAccess.granted;

  @override
  Future<List<LibraryTrack>> tracks() => read.future;
}
