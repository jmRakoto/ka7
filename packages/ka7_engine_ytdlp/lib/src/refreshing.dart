import 'dart:async';

import 'package:ka7_core/ka7_core.dart';

import 'daily_update.dart';

/// Failures no update can fix.
const _beyondUpdate = {
  FailureReason.private,
  FailureReason.unavailable,
  FailureReason.engineMissing,
};

/// Reads links with [engine]; when one fails while yt-dlp is out of date
/// (its launch update failed), updates yt-dlp and tries once more (KA-35).
final class RefreshingExtractor
    implements Extractor, StreamUrls, ChannelPictures {
  RefreshingExtractor(this.engine, {required this.refresh});

  final Extractor engine;

  /// Usually [DailyUpdate.refreshAfterFailure].
  final Future<Refresh> Function() refresh;

  @override
  String get name => engine.name;

  @override
  Future<Probe> probe(MediaEntry entry) => _retrying(() => engine.probe(entry));

  @override
  Future<String> streamUrl(String videoId, {required bool video}) =>
      switch (engine) {
        final StreamUrls urls => _retrying(
          () => urls.streamUrl(videoId, video: video),
        ),
        _ => throw const ProbeFailure(
          FailureReason.unknown,
          'no engine plays online',
        ),
      };

  @override
  Future<String?> pictureOf(String channelId) async => switch (engine) {
    final ChannelPictures pictures => pictures.pictureOf(channelId),
    _ => null,
  };

  Future<T> _retrying<T>(Future<T> Function() attempt) async {
    try {
      return await attempt();
    } on ProbeFailure catch (failure) {
      if (_beyondUpdate.contains(failure.reason)) rethrow;
      switch (await refresh()) {
        case Refresh.notNeeded:
          rethrow;
        case Refresh.updated:
          return attempt();
        case Refresh.failed:
          throw ProbeFailure(FailureReason.engineOutdated, failure.message);
      }
    }
  }
}

/// Downloads with [engine]; when a title fails while yt-dlp is out of date,
/// updates yt-dlp and downloads it once more (KA-35).
final class RefreshingDownloader implements Downloader {
  RefreshingDownloader(this.engine, {required this.refresh});

  final Downloader engine;

  /// Usually [DailyUpdate.refreshAfterFailure].
  final Future<Refresh> Function() refresh;

  @override
  Stream<DownloadProgress> download(DownloadRequest request) {
    StreamSubscription<DownloadProgress>? current;
    var cancelled = false;
    late final StreamController<DownloadProgress> progress;

    void run({required bool retry}) {
      current = engine
          .download(request)
          .listen(
            progress.add,
            onError: (Object error) async {
              final failure = error is DownloadFailure
                  ? error
                  : DownloadFailure(FailureReason.unknown, '$error');
              if (!retry || _beyondUpdate.contains(failure.reason)) {
                progress.addError(failure);
                return progress.close();
              }
              final answer = await refresh();
              if (cancelled) return;
              switch (answer) {
                case Refresh.notNeeded:
                  progress.addError(failure);
                  await progress.close();
                case Refresh.updated:
                  run(retry: false);
                case Refresh.failed:
                  progress.addError(
                    DownloadFailure(
                      FailureReason.engineOutdated,
                      failure.message,
                    ),
                  );
                  await progress.close();
              }
            },
            onDone: () {
              if (!progress.isClosed) progress.close();
            },
            cancelOnError: true,
          );
    }

    progress = StreamController(
      onListen: () => run(retry: true),
      onCancel: () {
        cancelled = true;
        return current?.cancel();
      },
    );
    return progress.stream;
  }
}
