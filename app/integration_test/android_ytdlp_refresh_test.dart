import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ka7/platform/android_ytdlp.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';
import 'package:path_provider/path_provider.dart';

/// Android, first launch offline (KA-35). Driven from outside by
/// tool/android/check_ytdlp_refresh.sh, which cuts the network before and
/// gives it back after the launch update:
///   tool/android/check_ytdlp_refresh.sh
/// This side wires the engine as main.dart does and says what happens
/// (« KA7 … » lines).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a failed launch update is run again by the first download', (
    tester,
  ) async {
    final ytDlp = AndroidYtDlp();
    DateTime? saved;
    final refreshes = <Refresh>[];
    final daily = DailyUpdate(
      AndroidEngineSetup(ytDlp),
      update: () => AndroidEngineSetup(ytDlp).updateYtDlp(),
      lastUpdate: () async => saved,
      saveUpdate: (at) async => saved = at,
      now: DateTime.now,
    );
    Future<Refresh> refresh() async {
      final answer = await daily.refreshAfterFailure();
      refreshes.add(answer);
      // ignore: avoid_print
      print('KA7 REFRESH ${answer.name}');
      return answer;
    }

    // The script cuts the network once the app is installed.
    await _until(() async => !await _online(), 'the network to go');
    // ignore: avoid_print
    print('KA7 OFFLINE');

    final status = await daily.check();
    expect(status.isReady, isTrue);
    expect(saved, isNull, reason: 'the launch update must fail offline');
    // ignore: avoid_print
    print('KA7 LAUNCH UPDATE FAILED');

    // The script gives the network back.
    await _until(_online, 'the network to come back');
    // ignore: avoid_print
    print('KA7 ONLINE');

    final folder = await getTemporaryDirectory();
    final destination = '${folder.path}/ka7-refresh-zoo.mp3';
    final file = File(destination);
    if (file.existsSync()) file.deleteSync();
    final downloader = RefreshingDownloader(
      YtDlpDownloader(start: ytDlp.start),
      refresh: refresh,
    );
    await downloader
        .download(
          DownloadRequest(
            videoId: 'jNQXAC9IVRw',
            format: MediaFormat.mp3,
            destination: destination,
            tags: const TrackTags(title: 'Me at the zoo'),
          ),
        )
        .drain<void>();

    expect(file.existsSync(), isTrue);
    expect(file.lengthSync(), greaterThan(10000));
    // ignore: avoid_print
    print(
      'KA7 DOWNLOADED ${file.lengthSync()} bytes, '
      'refreshes: ${refreshes.map((r) => r.name).join(',')}',
    );
    file.deleteSync();

    // The embedded yt-dlp may still read this video: then no title failed
    // and nothing was updated. The update itself must work now, without a
    // relaunch, as a failing title would ask for it.
    if (refreshes.isEmpty) {
      expect(await refresh(), Refresh.updated);
    }
    expect(saved, isNotNull);
    // ignore: avoid_print
    print('KA7 UPDATED ${refreshes.map((r) => r.name).join(',')}');
  });
}

Future<bool> _online() async {
  try {
    final found = await InternetAddress.lookup(
      'github.com',
    ).timeout(const Duration(seconds: 3));
    return found.isNotEmpty;
  } on Object {
    return false;
  }
}

Future<void> _until(Future<bool> Function() done, String what) async {
  final end = DateTime.now().add(const Duration(minutes: 2));
  while (!await done()) {
    if (DateTime.now().isAfter(end)) fail('timed out waiting for $what');
    await Future<void>.delayed(const Duration(seconds: 1));
  }
}
