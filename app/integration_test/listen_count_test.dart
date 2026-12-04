import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ka7/features/player/media_kit_backend.dart';
import 'package:ka7/features/player/player_controller.dart';
import 'package:ka7/features/player/track.dart';
import 'package:ka7_core/ka7_core.dart' show PlayCount;
import 'package:ka7_store/ka7_store.dart';
import 'package:media_kit/media_kit.dart' show MediaKit;

/// Listens counted on real playback (KA-19): libmpv, files made by ffmpeg,
/// the real store. `cd app && fvm flutter test
/// integration_test/listen_count_test.dart -d linux`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  late Directory folder;
  Future<String> tone(String name, int seconds) async {
    final path = '${folder.path}/$name.mp3';
    final made = await Process.run('ffmpeg', [
      '-loglevel', 'error', '-f', 'lavfi', //
      '-i', 'sine=frequency=440:duration=$seconds', path,
    ]);
    expect(made.exitCode, 0, reason: '${made.stderr}');
    return path;
  }

  setUpAll(() => folder = Directory.systemTemp.createTempSync('ka7_listen_'));
  tearDownAll(() => folder.deleteSync(recursive: true));

  Future<void> until(bool Function() done, {int seconds = 30}) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (!done()) {
      if (DateTime.now().isAfter(end)) fail('timed out');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a short song heard past its half counts once', (tester) async {
    final store = Ka7Store.inMemory();
    final backend = MediaKitBackend();
    final player = PlayerController(backend: backend, stats: store);
    addTearDown(() async {
      await backend.dispose();
      await store.close();
    });

    await player.playAll([
      Track(title: 'Short', videoId: 'short', path: await tone('short', 8)),
    ]);
    await until(() => player.position >= const Duration(seconds: 3));
    expect(await store.mostPlayed(), isEmpty);
    await until(() => player.position >= const Duration(seconds: 5));
    await until(() => !player.playing);
    expect(await store.mostPlayed(), [const PlayCount('short', 1)]);
  });

  testWidgets('a jump near the end is not a listen', (tester) async {
    final store = Ka7Store.inMemory();
    final backend = MediaKitBackend();
    final player = PlayerController(backend: backend, stats: store);
    addTearDown(() async {
      await backend.dispose();
      await store.close();
    });

    await player.playAll([
      Track(title: 'Long', videoId: 'long', path: await tone('long', 120)),
    ]);
    await until(() => player.position > Duration.zero);
    await player.seek(const Duration(seconds: 110));
    await until(() => !player.playing, seconds: 20);
    expect(await store.mostPlayed(), isEmpty);
  });
}
