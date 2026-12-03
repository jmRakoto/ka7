import 'dart:async';

import 'engine_binaries.dart';

/// What [DailyUpdate.refreshAfterFailure] did.
enum Refresh {
  /// yt-dlp is up to date, or not Ka7's to update: the failure stands.
  notNeeded,

  /// yt-dlp was just updated: worth trying the title again.
  updated,

  /// The update failed again: yt-dlp is too old to read YouTube.
  failed,
}

/// Updates yt-dlp at most once a day, silently, when the tools are checked:
/// YouTube changes faster than the app ships. When that update failed (first
/// launch offline), a failing title updates it again (KA-35).
final class DailyUpdate implements EngineSetup {
  DailyUpdate(
    this.setup, {
    required this.update,
    required this.lastUpdate,
    required this.saveUpdate,
    required this.now,
    this.timeout = const Duration(minutes: 1),
    this.retryAfter = const Duration(seconds: 30),
    bool Function(String ytDlp)? manages,
  }) : manages = manages ?? _any;

  final EngineSetup setup;

  /// Runs the update; true when it succeeded.
  final Future<bool> Function() update;

  /// When the last update succeeded; null if never.
  final Future<DateTime?> Function() lastUpdate;
  final Future<void> Function(DateTime at) saveUpdate;
  final DateTime Function() now;

  /// Past this, the app opens with the yt-dlp it has.
  final Duration timeout;

  /// After a failed refresh, the titles failing next get the same answer
  /// without a new try until this has passed: no loop over a playlist.
  final Duration retryAfter;

  /// Whether the app may update this yt-dlp: not the system's (desktop PATH).
  final bool Function(String ytDlp) manages;

  static bool _any(String _) => true;

  String? _ytDlp;
  DateTime? _updatedAt;
  DateTime? _failedAt;
  Future<Refresh>? _running;

  @override
  Future<EngineStatus> check() async {
    final status = await setup.check();
    _ytDlp = status.ytDlp;
    if (await _mayUpdate()) await _update();
    return status;
  }

  /// Called when a title failed: updates yt-dlp when the last update is
  /// missing or a day old, one update for every title failing together.
  Future<Refresh> refreshAfterFailure() =>
      _running ??= _refresh().whenComplete(() => _running = null);

  Future<Refresh> _refresh() async {
    if (!await _mayUpdate()) return Refresh.notNeeded;
    if (_failedAt case final at? when now().difference(at) < retryAfter) {
      return Refresh.failed;
    }
    if (await _update()) return Refresh.updated;
    _failedAt = now();
    return Refresh.failed;
  }

  Future<bool> _mayUpdate() async {
    final ytDlp = _ytDlp;
    if (ytDlp == null || !manages(ytDlp)) return false;
    final last = _updatedAt ?? await lastUpdate();
    return last == null || now().difference(last) >= const Duration(days: 1);
  }

  Future<bool> _update() async {
    try {
      if (await update().timeout(timeout)) {
        final at = _updatedAt = now();
        await saveUpdate(at);
        return true;
      }
    } on Object {
      // Offline or GitHub unreachable: the current yt-dlp still runs.
    }
    return false;
  }

  @override
  Stream<double> install(EngineTool tool) => setup.install(tool);
}
