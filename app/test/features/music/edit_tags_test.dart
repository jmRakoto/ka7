import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/features/player/player_controller.dart';
import 'package:ka7/features/player/player_hub_screen.dart';
import 'package:ka7/features/player/track.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';
import 'package:ka7_store/ka7_store.dart';

import '../../helpers/fake_media_backend.dart';
import '../../helpers/pump_app.dart';

final _iarivo = LibraryTrack(
  id: '42',
  title: 'Iarivo',
  artist: 'Dama',
  album: 'Ankoatra',
  trackNumber: 7,
  year: 2003,
  format: 'mp3',
  location: '/home/me/Musique/Dama/Iarivo.mp3',
  artwork: '/covers/ankoatra.jpg',
  added: DateTime(2026, 12, 1),
);

final _demo = LibraryTrack(
  id: '43',
  title: 'Demo',
  format: 'wav',
  location: '/home/me/Musique/demo.wav',
  added: DateTime(2026, 12, 1),
);

/// Writes when told to: the wait shows meanwhile.
class _SlowWriter implements TagWriter {
  final done = Completer<void>();

  @override
  Future<LibraryTrack> write(LibraryTrack track, TagEdit edit) async {
    await done.future;
    return edit.applyTo(track);
  }
}

void main() {
  late Ka7Store store;
  late FakeMediaBackend backend;
  late PlayerController player;
  late FakeTagWriter writer;
  late LibraryRepository repository;
  late List<String?> images;

  setUp(() {
    store = Ka7Store.inMemory();
    backend = FakeMediaBackend();
    player = PlayerController(backend: backend);
    writer = FakeTagWriter();
    images = [];
    repository = LibraryRepository(
      source: FakeLibrarySource(library: [_iarivo, _demo]),
      index: FakeLibraryIndex(),
    );
  });
  tearDown(() => store.close());

  Future<void> pumpHub(WidgetTester tester, {TagWriter? tagWriter}) async {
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
        tagWriter: tagWriter ?? writer,
        pickImage: () async => images.isEmpty ? null : images.removeAt(0),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, String title) async {
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text(title),
          matching: find.byType(ListTile),
        ),
        matching: find.byTooltip('Actions'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openEditor(WidgetTester tester) async {
    await openMenu(tester, 'Iarivo');
    await tester.tap(find.text('Modifier les infos'));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  /// The writer answers outside the test's fake time.
  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Enregistrer'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  group('menu ⋮', () {
    testWidgets('Modifier les infos, Voir l’album, Voir l’artiste', (
      tester,
    ) async {
      await pumpHub(tester);

      await openMenu(tester, 'Iarivo');

      expect(find.text('Modifier les infos'), findsOneWidget);
      expect(find.text("Voir l'album"), findsOneWidget);
      expect(find.text("Voir l'artiste"), findsOneWidget);
      expect(find.text('Lire ensuite'), findsOneWidget);
    });

    testWidgets("Voir l'album opens its page", (tester) async {
      await pumpHub(tester);
      await openMenu(tester, 'Iarivo');

      await tester.tap(find.text("Voir l'album"));
      await tester.pumpAndSettle();

      expect(find.text('Ankoatra'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.textContaining('2003 · 1 titre'), findsOneWidget);
      // The album's page, not its artist's.
      expect(find.text('1 album · 1 titre'), findsNothing);
    });

    testWidgets("Voir l'artiste opens its page", (tester) async {
      await pumpHub(tester);
      await openMenu(tester, 'Iarivo');

      await tester.tap(find.text("Voir l'artiste"));
      await tester.pumpAndSettle();

      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('1 album · 1 titre'), findsOneWidget);
    });

    testWidgets('a format Ka7 cannot write: no « Modifier les infos »', (
      tester,
    ) async {
      await pumpHub(tester);

      await openMenu(tester, 'Demo');

      expect(find.text('Modifier les infos'), findsNothing);
      expect(find.text("Voir l'album"), findsNothing);
      expect(find.text("Voir l'artiste"), findsNothing);
    });
  });

  group('« Modifier les infos »', () {
    testWidgets('filled with the tags, the file and its format', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpHub(tester);

      await openEditor(tester);

      expect(field('Titre'), findsOneWidget);
      expect(find.text('Iarivo'), findsWidgets);
      expect(find.text('Dama'), findsOneWidget);
      expect(find.text('Ankoatra'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('2003'), findsOneWidget);
      expect(find.text('/home/me/Musique/Dama/Iarivo.mp3'), findsOneWidget);
      expect(find.text('MP3'), findsOneWidget);
      expect(find.textContaining('Android'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('Android: says it will ask first', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await pumpHub(tester);

      await openEditor(tester);

      expect(find.textContaining('Android te demandera'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('saved: written, then the list and the player follow', (
      tester,
    ) async {
      await pumpHub(tester);
      await tester.runAsync(() => player.playAll([Track.ofLibrary(_iarivo)]));
      await openEditor(tester);

      await tester.enterText(field('Titre'), 'Iarivo (live)');
      await tester.enterText(field('Année'), '2004');
      await tester.enterText(field('Album'), '');
      await save(tester);

      final [(track, edit)] = writer.writes;
      expect(track, _iarivo);
      expect(edit.title, 'Iarivo (live)');
      expect(edit.artist, 'Dama');
      expect(edit.album, isNull);
      expect(edit.trackNumber, 7);
      expect(edit.year, 2004);
      expect(edit.artwork, isA<KeepArtwork>());
      expect(find.text('Modifier les infos'), findsNothing);
      // In the list, and in « En cours de lecture ».
      expect(find.text('Iarivo (live)'), findsNWidgets(2));
      expect(find.text('Iarivo'), findsNothing);
      expect(repository.tracks!.first.title, 'Iarivo (live)');
      expect(player.current?.title, 'Iarivo (live)');
    });

    testWidgets('Annuler: nothing written', (tester) async {
      await pumpHub(tester);
      await openEditor(tester);

      await tester.enterText(field('Titre'), 'Autre');
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(writer.writes, isEmpty);
      expect(find.text('Iarivo'), findsOneWidget);
    });

    testWidgets('an empty title cannot be saved', (tester) async {
      await pumpHub(tester);
      await openEditor(tester);

      await tester.enterText(field('Titre'), '  ');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(writer.writes, isEmpty);
      expect(find.text('Le titre ne peut pas être vide.'), findsOneWidget);
    });

    testWidgets('a number that is not one cannot be saved', (tester) async {
      await pumpHub(tester);
      await openEditor(tester);

      await tester.enterText(field('Année'), '20o4');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(writer.writes, isEmpty);
    });

    testWidgets('a new cover from a picture', (tester) async {
      images = ['/home/me/Images/pochette.jpg'];
      await pumpHub(tester);
      await openEditor(tester);

      await tester.tap(find.text('Changer la pochette'));
      await tester.pumpAndSettle();
      await save(tester);

      final edit = writer.writes.single.$2;
      expect(
        (edit.artwork as ReplaceArtwork).imagePath,
        '/home/me/Images/pochette.jpg',
      );
    });

    testWidgets('the cover removed', (tester) async {
      await pumpHub(tester);
      await openEditor(tester);

      await tester.tap(find.text('Retirer la pochette'));
      await tester.pumpAndSettle();
      await save(tester);

      expect(writer.writes.single.$2.artwork, isA<RemoveArtwork>());
    });

    testWidgets('while writing: a wait, no second save', (tester) async {
      final slow = _SlowWriter();
      await pumpHub(tester, tagWriter: slow);
      await openEditor(tester);

      await tester.tap(find.text('Enregistrer'));
      await tester.pump();

      expect(find.text('Enregistrement…'), findsOneWidget);
      expect(
        tester
            .widget<ButtonStyleButton>(
              find.ancestor(
                of: find.text('Enregistrement…'),
                matching: find.bySubtype<ButtonStyleButton>(),
              ),
            )
            .enabled,
        isFalse,
      );
      slow.done.complete();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('Enregistrement…'), findsNothing);
    });

    for (final (reason, says) in [
      (TagWriteError.permissionDenied, "Android n'a pas laissé Ka7"),
      (TagWriteError.fileMissing, "Le fichier n'est plus là"),
      (TagWriteError.verifyFailed, "n'a pas pu être vérifiée"),
      (TagWriteError.unknown, "n'ont pas pu être enregistrées"),
    ]) {
      testWidgets('${reason.name}: said plainly, file kept, still here', (
        tester,
      ) async {
        writer.failure = TagWriteFailure(reason, 'ffmpeg exited 1');
        await pumpHub(tester);
        await openEditor(tester);

        await tester.enterText(field('Titre'), 'Autre');
        await save(tester);

        expect(find.textContaining(says), findsOneWidget);
        expect(
          find.textContaining("Le fichier n'a pas été modifié."),
          findsOneWidget,
        );
        expect(find.textContaining('ffmpeg'), findsNothing);
        expect(find.text('Enregistrer'), findsOneWidget);
        expect(repository.tracks!.first.title, 'Iarivo');
      });
    }
  });
}
