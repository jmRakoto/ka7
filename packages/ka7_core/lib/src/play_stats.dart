/// How many times a track was listened to.
final class PlayCount {
  const PlayCount(this.trackId, this.count);

  final String trackId;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is PlayCount && other.trackId == trackId && other.count == count;

  @override
  int get hashCode => Object.hash(trackId, count);

  @override
  String toString() => 'PlayCount($trackId, $count)';
}

/// Listening history behind the automatic lists.
abstract interface class PlayStats {
  /// One listen of [trackId] at [at] (the player decides what counts).
  Future<void> recordPlay(String trackId, DateTime at);

  /// Most listened first; on a tie, the one listened to last first.
  Future<List<PlayCount>> mostPlayed({int limit = 50});

  /// Track ids, last listened first, each once.
  Future<List<String>> recentlyPlayed({int limit = 25});

  /// Track ids added within [within] before [now], newest first.
  Future<List<String>> recentlyAdded({
    required DateTime now,
    Duration within = const Duration(days: 30),
  });
}
