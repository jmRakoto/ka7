import 'dart:async';

import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';
import 'package:test/test.dart';

/// Fails with the queued reasons, then succeeds.
final class FlakyEngine implements Extractor, Downloader, StreamUrls {
  FlakyEngine([List<FailureReason> failures = const []])
    : _failures = [...failures];

  final List<FailureReason> _failures;
  int calls = 0;

  @override
  String get name => 'yt-dlp';

  FailureReason? _next() {
    calls++;
    return _failures.isEmpty ? null : _failures.removeAt(0);
  }

  @override
  Future<Probe> probe(MediaEntry entry) async {
    if (_next() case final reason?) throw ProbeFailure(reason, 'HTTP 403');
    return const Probe(title: 'Besorongola', items: []);
  }

  @override
  Future<String> streamUrl(String videoId, {required bool video}) async {
    if (_next() case final reason?) throw ProbeFailure(reason, 'HTTP 403');
    return 'https://stream/$videoId';
  }

  @override
  Stream<DownloadProgress> download(DownloadRequest request) async* {
    if (_next() case final reason?) {
      throw DownloadFailure(reason, 'HTTP 403');
    }
    yield const DownloadProgress(fraction: 1);
  }
}

const _video = VideoEntry(
  'https://youtu.be/abcdefghijk',
  videoId: 'abcdefghijk',
);

const _request = DownloadRequest(
  videoId: 'abcdefghijk',
  format: MediaFormat.mp3,
  destination: '/m/Besorongola.mp3',
  tags: TrackTags(title: 'Besorongola'),
);

void main() {
  late int refreshes;

  Future<Refresh> Function() answering(Refresh answer) => () async {
    refreshes++;
    return answer;
  };

  setUp(() => refreshes = 0);

  group('RefreshingExtractor', () {
    test('updates yt-dlp and tries the link once more', () async {
      final engine = FlakyEngine([FailureReason.unknown]);
      final extractor = RefreshingExtractor(
        engine,
        refresh: answering(Refresh.updated),
      );

      final probe = await extractor.probe(_video);

      expect(probe.title, 'Besorongola');
      expect(engine.calls, 2);
      expect(refreshes, 1);
    });

    test('tries only once more', () async {
      final engine = FlakyEngine([
        FailureReason.unknown,
        FailureReason.unknown,
      ]);
      final extractor = RefreshingExtractor(
        engine,
        refresh: answering(Refresh.updated),
      );

      await expectLater(
        extractor.probe(_video),
        throwsA(
          isA<ProbeFailure>().having(
            (f) => f.reason,
            'reason',
            FailureReason.unknown,
          ),
        ),
      );
      expect(engine.calls, 2);
      expect(refreshes, 1);
    });

    test('says the engine is out of date when the update fails', () async {
      final extractor = RefreshingExtractor(
        FlakyEngine([FailureReason.unknown]),
        refresh: answering(Refresh.failed),
      );

      await expectLater(
        extractor.probe(_video),
        throwsA(
          isA<ProbeFailure>()
              .having((f) => f.reason, 'reason', FailureReason.engineOutdated)
              .having((f) => f.message, 'message', 'HTTP 403'),
        ),
      );
    });

    test('keeps the failure when yt-dlp is up to date', () async {
      final engine = FlakyEngine([FailureReason.network]);
      final extractor = RefreshingExtractor(
        engine,
        refresh: answering(Refresh.notNeeded),
      );

      await expectLater(
        extractor.probe(_video),
        throwsA(
          isA<ProbeFailure>().having(
            (f) => f.reason,
            'reason',
            FailureReason.network,
          ),
        ),
      );
      expect(engine.calls, 1);
    });

    test('a private or removed video needs no update', () async {
      for (final reason in [FailureReason.private, FailureReason.unavailable]) {
        final extractor = RefreshingExtractor(
          FlakyEngine([reason]),
          refresh: answering(Refresh.updated),
        );
        await expectLater(
          extractor.probe(_video),
          throwsA(isA<ProbeFailure>()),
        );
      }
      expect(refreshes, 0);
    });

    test('plays online after an update too', () async {
      final engine = FlakyEngine([FailureReason.unknown]);
      final extractor = RefreshingExtractor(
        engine,
        refresh: answering(Refresh.updated),
      );

      expect(
        await extractor.streamUrl('abcdefghijk', video: false),
        'https://stream/abcdefghijk',
      );
    });
  });

  group('RefreshingDownloader', () {
    test('updates yt-dlp and downloads the title once more', () async {
      final engine = FlakyEngine([FailureReason.unknown]);
      final downloader = RefreshingDownloader(
        engine,
        refresh: answering(Refresh.updated),
      );

      final progress = await downloader.download(_request).toList();

      expect([for (final p in progress) p.fraction], [1]);
      expect(engine.calls, 2);
    });

    test('says the engine is out of date when the update fails', () async {
      final downloader = RefreshingDownloader(
        FlakyEngine([FailureReason.network]),
        refresh: answering(Refresh.failed),
      );

      await expectLater(
        downloader.download(_request).toList(),
        throwsA(
          isA<DownloadFailure>().having(
            (f) => f.reason,
            'reason',
            FailureReason.engineOutdated,
          ),
        ),
      );
    });

    test('keeps the failure when yt-dlp is up to date, and tries only once '
        'more', () async {
      for (final (answer, calls) in [
        (Refresh.notNeeded, 1),
        (Refresh.updated, 2),
      ]) {
        final engine = FlakyEngine([
          FailureReason.unknown,
          FailureReason.unknown,
        ]);
        await expectLater(
          RefreshingDownloader(
            engine,
            refresh: answering(answer),
          ).download(_request).toList(),
          throwsA(
            isA<DownloadFailure>().having(
              (f) => f.reason,
              'reason',
              FailureReason.unknown,
            ),
          ),
        );
        expect(engine.calls, calls);
      }
    });
  });
}
