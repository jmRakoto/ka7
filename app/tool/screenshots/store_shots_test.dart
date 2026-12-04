// Store screenshots of Ka7 1.0 (APKPure, Uptodown): phone, 1080 × 2040,
// 24-bit PNG, French and English, with royalty-free music only (Kevin
// MacLeod on incompetech.com, CC BY 4.0; Musopen recordings, public domain)
// and nothing from YouTube. Not part of the test suite:
//   cd app && KA7_STORE_SHOTS=../dist/store fvm flutter test tool/screenshots/store_shots_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/app.dart';
import 'package:ka7/l10n/app_localizations.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';
import 'package:ka7_store/ka7_store.dart';

import '../../test/helpers/controlled_downloader.dart';
import '../../test/helpers/fake_extractor.dart';
import '../../test/helpers/fake_media_backend.dart';
import 'png24.dart';

final _out = Platform.environment['KA7_STORE_SHOTS'] ?? 'build/store';
final _fonts =
    '${Platform.environment['HOME']}/fvm/versions/stable/bin/cache/artifacts/material_fonts';

/// A phone: 360 × 680 points at 3 pixels each.
const _logical = Size(360, 680);
const _ratio = 3.0;

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('$_fonts/$file').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('Roboto', [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
  ]);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

var _id = 0;

LibraryTrack _song(
  String title,
  String artist, {
  String? album,
  int? number,
  required int seconds,
  String format = 'mp3',
  int daysAgo = 60,
}) {
  final id = '${_id++}';
  return LibraryTrack(
    id: id,
    title: title,
    artist: artist,
    album: album,
    trackNumber: number,
    duration: Duration(seconds: seconds),
    format: format,
    location: '/storage/emulated/0/Music/$title.$format',
    added: DateTime.now().subtract(Duration(days: daysAgo)),
  );
}

const _macLeod = 'Kevin MacLeod';
const _moonlight = 'Piano Sonata No. 14 "Moonlight"';
const _nocturnes = 'Nocturnes, Op. 9';

/// Royalty-free music: Kevin MacLeod (incompetech.com, CC BY 4.0), and
/// public-domain works as recorded by Musopen.
final _library = [
  _song('Monkeys Spinning Monkeys', _macLeod, seconds: 125, daysAgo: 3),
  _song('Sneaky Snitch', _macLeod, seconds: 136, daysAgo: 5),
  _song('Carefree', _macLeod, seconds: 207, daysAgo: 12),
  _song('Fluffing a Duck', _macLeod, seconds: 80, daysAgo: 20),
  _song('Local Forecast - Elevator', _macLeod, seconds: 191),
  _song('Wallpaper', _macLeod, seconds: 205),
  _song('Investigations', _macLeod, seconds: 173),
  _song(
    'I. Adagio sostenuto',
    'Ludwig van Beethoven',
    album: _moonlight,
    number: 1,
    seconds: 340,
    format: 'flac',
  ),
  _song(
    'II. Allegretto',
    'Ludwig van Beethoven',
    album: _moonlight,
    number: 2,
    seconds: 135,
    format: 'flac',
  ),
  _song(
    'III. Presto agitato',
    'Ludwig van Beethoven',
    album: _moonlight,
    number: 3,
    seconds: 425,
    format: 'flac',
  ),
  _song(
    'Nocturne Op. 9 No. 1',
    'Frédéric Chopin',
    album: _nocturnes,
    number: 1,
    seconds: 330,
  ),
  _song(
    'Nocturne Op. 9 No. 2',
    'Frédéric Chopin',
    album: _nocturnes,
    number: 2,
    seconds: 270,
  ),
  _song(
    'Nocturne Op. 9 No. 3',
    'Frédéric Chopin',
    album: _nocturnes,
    number: 3,
    seconds: 400,
  ),
  _song(
    'Gymnopédie No. 1',
    'Erik Satie',
    album: 'Gymnopédies',
    number: 1,
    seconds: 200,
  ),
  _song(
    'Gymnopédie No. 2',
    'Erik Satie',
    album: 'Gymnopédies',
    number: 2,
    seconds: 160,
  ),
  _song(
    'Gymnopédie No. 3',
    'Erik Satie',
    album: 'Gymnopédies',
    number: 3,
    seconds: 150,
  ),
  _song(
    'I. Prélude',
    'Johann Sebastian Bach',
    album: 'Cello Suite No. 1',
    number: 1,
    seconds: 150,
  ),
  _song(
    'II. Allemande',
    'Johann Sebastian Bach',
    album: 'Cello Suite No. 1',
    number: 2,
    seconds: 260,
  ),
];

/// More of Kevin MacLeod's music, to add.
const _toAdd = Probe(
  title: 'Kevin MacLeod',
  playlistId: 'PLka7StoreShots000000000001',
  items: [
    ProbeItem(
      videoId: 'kmScheming1',
      title: 'Scheming Weasel (faster version)',
      duration: Duration(minutes: 2, seconds: 50),
    ),
    ProbeItem(
      videoId: 'kmPixelPolk',
      title: 'Pixel Peeker Polka - faster',
      duration: Duration(minutes: 3, seconds: 17),
    ),
    ProbeItem(
      videoId: 'kmCipher001',
      title: 'Cipher',
      duration: Duration(minutes: 2, seconds: 42),
    ),
    ProbeItem(
      videoId: 'kmMerryGo01',
      title: 'Merry Go',
      duration: Duration(minutes: 1, seconds: 58),
    ),
  ],
);

const _link =
    'https://www.youtube.com/playlist?list=PLka7StoreShots000000000001';

void main() {
  setUpAll(_loadFonts);

  for (final language in ['fr', 'en']) {
    testWidgets('store $language', (tester) async {
      final l10n = lookupAppLocalizations(Locale(language));
      tester.view
        ..physicalSize = _logical * _ratio
        ..devicePixelRatio = _ratio;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final folder = Directory('$_out/$language')..createSync(recursive: true);
      Future<void> shot(String name) async {
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
        final png = await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: _ratio);
          final rgba = await image.toByteData();
          return encodePng24(
            image.width,
            image.height,
            rgba!.buffer.asUint8List(),
          );
        });
        // What the stores ask: JPEG or 24-bit PNG, sides at most 2:1.
        final info = pngInfo(png!);
        expect(info.colorType, 2);
        expect(info.bitDepth, 8);
        expect((info.width, info.height), (1080, 2040));
        expect(info.height / info.width, lessThanOrEqualTo(2));
        File('${folder.path}/$name.png').writeAsBytesSync(png);
      }

      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final store = Ka7Store.inMemory();
      addTearDown(store.close);
      await store.setSetting('language', language);
      await store.setSetting('onboarding.done', '1');
      // Listens behind the automatic lists.
      final listened = DateTime.now().subtract(const Duration(hours: 3));
      for (final (title, times) in [
        ('Monkeys Spinning Monkeys', 9),
        ('Gymnopédie No. 1', 7),
        ('I. Adagio sostenuto', 5),
        ('Carefree', 4),
        ('Nocturne Op. 9 No. 2', 3),
        ('Sneaky Snitch', 2),
      ]) {
        final id = _library.singleWhere((t) => t.title == title).id;
        for (var i = 0; i < times; i++) {
          await store.recordPlay(id, listened.add(Duration(minutes: i)));
        }
      }
      final backend = FakeMediaBackend();
      final downloader = ControlledDownloader();
      await tester.pumpWidget(
        RepaintBoundary(
          child: Ka7App(
            enginesFor: (_, _) => (
              extractor: FakeExtractor({_link: _toAdd}),
              downloader: downloader,
            ),
            store: store,
            formats: const [MediaFormat.mp3, MediaFormat.m4a, MediaFormat.mp4],
            defaultFolders: const {
              MediaFormat.mp3: '/storage/emulated/0/Music/Ka7',
              MediaFormat.mp4: '/storage/emulated/0/Movies/Ka7',
            },
            shownFolder: (format) =>
                format == MediaFormat.mp4 ? 'Movies/Ka7' : 'Music/Ka7',
            distribution: Distribution.store,
            mediaBackend: () => backend,
            librarySource: FakeLibrarySource(library: _library),
            tagWriter: FakeTagWriter(),
            pickImage: () async => null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. The library.
      await tap(find.text(l10n.navMusic).last);
      await shot('01-library');

      // 2. An album.
      await tap(find.textContaining('Albums ·'));
      await tap(find.text(_moonlight).first);
      await shot('02-album');

      // 3. The player.
      await tap(find.text('I. Adagio sostenuto'));
      backend
        ..lasts(const Duration(minutes: 5, seconds: 40))
        ..at(const Duration(minutes: 2, seconds: 7));
      await tester.pumpAndSettle();
      await tap(find.byType(BackButton));
      await tap(find.bySemanticsLabel(l10n.playerOpen));
      backend.at(const Duration(minutes: 2, seconds: 7));
      await shot('03-player');
      await tap(find.byIcon(Icons.keyboard_arrow_down));

      // 4. « Modifier les infos ».
      await tap(find.textContaining(l10n.playerTitles(0).split(' ').first));
      // A song with an album and a number, found by the search.
      await tester.enterText(
        find.byKey(const ValueKey('player-search')),
        'Gymnopédie No. 1',
      );
      await tester.pumpAndSettle();
      await tap(find.byTooltip(l10n.actions).first);
      await tap(find.text(l10n.editTags));
      await shot('04-edit-info');
      await tap(find.byType(BackButton));
      await tester.enterText(find.byKey(const ValueKey('player-search')), '');
      await tester.pumpAndSettle();

      // 5. The automatic lists.
      await tap(find.textContaining(l10n.playerLists(0).split(' ').first));
      await tap(find.text(l10n.autoMostPlayed));
      await shot('05-most-played');
      await tap(find.byType(BackButton));

      // 6. Adding music.
      await tap(find.text(l10n.navAdd).last);
      await tester.enterText(find.byType(TextField).first, _link);
      await tester.pumpAndSettle();
      await tap(find.text(l10n.previewButton));
      await tap(find.text(l10n.downloadButton));
      downloader
        ..progress('kmScheming1', 0.64, speed: 1900000)
        ..progress('kmPixelPolk', 0.21, speed: 1100000);
      await shot('06-download');
      // The queue still runs: its streams end with the test.
      for (final controller in downloader.controllers.values) {
        await controller.close();
      }
    });
  }
}
