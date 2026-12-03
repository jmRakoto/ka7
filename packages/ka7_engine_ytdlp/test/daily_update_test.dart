import 'dart:async';

import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';
import 'package:test/test.dart';

/// Tools found or not; installs are not exercised here.
final class FakeSetup implements EngineSetup {
  FakeSetup({this.ytDlp = '/data/bin/yt-dlp'});

  final String? ytDlp;

  @override
  Future<EngineStatus> check() async =>
      EngineStatus(ytDlp: ytDlp, ffmpeg: '/data/bin/ffmpeg');

  @override
  Stream<double> install(EngineTool tool) => const Stream.empty();
}

final _now = DateTime.utc(2026, 11, 2, 9);

void main() {
  late int updates;
  late List<DateTime> saved;

  setUp(() {
    updates = 0;
    saved = [];
  });

  DailyUpdate daily({
    DateTime? last,
    FakeSetup? setup,
    Future<bool> Function()? update,
  }) => DailyUpdate(
    setup ?? FakeSetup(),
    update:
        update ??
        () async {
          updates++;
          return true;
        },
    lastUpdate: () async => last,
    saveUpdate: (at) async => saved.add(at),
    now: () => _now,
    timeout: const Duration(milliseconds: 20),
  );

  test('updates yt-dlp on the first check and remembers when', () async {
    final status = await daily().check();

    expect(updates, 1);
    expect(saved, [_now]);
    expect(status.ytDlp, '/data/bin/yt-dlp');
  });

  test('skips the update when the last one is less than a day old', () async {
    await daily(last: _now.subtract(const Duration(hours: 23))).check();

    expect(updates, 0);
    expect(saved, isEmpty);
  });

  test('updates again once a day has passed', () async {
    await daily(last: _now.subtract(const Duration(days: 1))).check();

    expect(updates, 1);
  });

  test('does not update when yt-dlp is missing', () async {
    final status = await daily(setup: FakeSetup(ytDlp: null)).check();

    expect(updates, 0);
    expect(status.missing, [EngineTool.ytDlp]);
  });

  test('tries again next launch when the update fails', () async {
    final failing = [
      () async => false,
      () async => throw Exception('offline'),
      () => Completer<bool>().future,
    ];

    for (final update in failing) {
      final status = await daily(update: update).check();
      expect(status.isReady, isTrue);
    }
    expect(saved, isEmpty);
  });

  group('refreshAfterFailure', () {
    DailyUpdate failing({
      DateTime? last,
      FakeSetup? setup,
      List<bool>? results,
      bool Function(String ytDlp)? manages,
      Duration retryAfter = const Duration(seconds: 30),
      DateTime Function()? now,
    }) {
      final queue = [...?results];
      return DailyUpdate(
        setup ?? FakeSetup(),
        update: () async {
          updates++;
          return queue.isEmpty ? true : queue.removeAt(0);
        },
        lastUpdate: () async => last,
        saveUpdate: (at) async => saved.add(at),
        now: now ?? () => _now,
        timeout: const Duration(milliseconds: 20),
        retryAfter: retryAfter,
        manages: manages,
      );
    }

    test('updates yt-dlp again when the launch update failed', () async {
      final daily = failing(results: [false, true]);
      await daily.check();

      expect(await daily.refreshAfterFailure(), Refresh.updated);
      expect(updates, 2);
      expect(saved, [_now]);
    });

    test(
      'leaves a recent update alone: the failure is something else',
      () async {
        final daily = failing(last: _now.subtract(const Duration(hours: 2)));
        await daily.check();

        expect(await daily.refreshAfterFailure(), Refresh.notNeeded);
        expect(updates, 0);
      },
    );

    test('runs one update for titles failing together', () async {
      final daily = failing(results: [false]);
      await daily.check();

      final both = await Future.wait([
        daily.refreshAfterFailure(),
        daily.refreshAfterFailure(),
      ]);

      expect(both, [Refresh.updated, Refresh.updated]);
      expect(updates, 2);
    });

    test('says so when the update fails again, without trying at once '
        'for the next title', () async {
      final daily = failing(results: [false, false]);
      await daily.check();

      expect(await daily.refreshAfterFailure(), Refresh.failed);
      expect(await daily.refreshAfterFailure(), Refresh.failed);
      expect(updates, 2);
      expect(saved, isEmpty);
    });

    test('tries again once the pause is over', () async {
      var clock = _now;
      final daily = failing(results: [false, false], now: () => clock);
      await daily.check();
      await daily.refreshAfterFailure();

      clock = clock.add(const Duration(seconds: 31));

      expect(await daily.refreshAfterFailure(), Refresh.updated);
      expect(updates, 3);
    });

    test('a hanging or crashing update is a failed one', () async {
      for (final update in [
        () => Completer<bool>().future,
        () async => throw Exception('offline'),
      ]) {
        final daily = DailyUpdate(
          FakeSetup(),
          update: update,
          lastUpdate: () async => null,
          saveUpdate: (at) async => saved.add(at),
          now: () => _now,
          timeout: const Duration(milliseconds: 20),
        );
        await daily.check();
        expect(await daily.refreshAfterFailure(), Refresh.failed);
      }
    });

    test('never touches a yt-dlp the app does not manage', () async {
      final daily = failing(
        results: [false],
        setup: FakeSetup(ytDlp: '/usr/bin/yt-dlp'),
        manages: (path) => path.startsWith('/data/'),
      );
      await daily.check();

      expect(await daily.refreshAfterFailure(), Refresh.notNeeded);
      expect(updates, 0);
    });

    test('nothing to refresh without yt-dlp', () async {
      final daily = failing(setup: FakeSetup(ytDlp: null));
      await daily.check();

      expect(await daily.refreshAfterFailure(), Refresh.notNeeded);
    });
  });
}
