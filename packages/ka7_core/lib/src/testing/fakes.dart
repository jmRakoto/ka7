import '../library.dart';
import '../library_repository.dart';
import '../play_stats.dart';
import '../tag_writer.dart';

/// [LibrarySource] double: fixed tracks and access.
class FakeLibrarySource implements LibrarySource {
  FakeLibrarySource({
    this.library = const [],
    this.state = LibraryAccess.granted,
    LibraryAccess? answer,
  }) : answer = answer ?? state;

  /// What [tracks] returns when access allows it.
  List<LibraryTrack> library;

  /// The current access.
  LibraryAccess state;

  /// The user's answer to [requestAccess].
  LibraryAccess answer;

  /// Times [requestAccess] was called.
  int requests = 0;

  /// Times [tracks] was called.
  int reads = 0;

  @override
  Future<LibraryAccess> access() async => state;

  @override
  Future<LibraryAccess> requestAccess() async {
    requests++;
    return state = answer;
  }

  @override
  Future<List<LibraryTrack>> tracks() async {
    reads++;
    return state == LibraryAccess.denied ? const [] : List.of(library);
  }
}

/// [PlayStats] in memory, with the same rules as the store.
class FakePlayStats implements PlayStats {
  FakePlayStats({this.library = const []});

  /// Tracks [recentlyAdded] picks from.
  List<LibraryTrack> library;

  /// Every listen recorded, in order.
  final plays = <(String, DateTime)>[];

  @override
  Future<void> recordPlay(String trackId, DateTime at) async =>
      plays.add((trackId, at));

  @override
  Future<List<PlayCount>> mostPlayed({int limit = 50}) async {
    final counts = <String, int>{};
    final last = <String, DateTime>{};
    for (final (id, at) in plays) {
      counts[id] = (counts[id] ?? 0) + 1;
      if (last[id] == null || at.isAfter(last[id]!)) last[id] = at;
    }
    final ids = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : last[b]!.compareTo(last[a]!);
      });
    return [for (final id in ids.take(limit)) PlayCount(id, counts[id]!)];
  }

  @override
  Future<List<String>> recentlyPlayed({int limit = 25}) async {
    final newest = plays.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    return {for (final (id, _) in newest) id}.take(limit).toList();
  }

  @override
  Future<List<String>> recentlyAdded({
    required DateTime now,
    Duration within = const Duration(days: 30),
  }) async {
    final since = now.subtract(within);
    final recent = library.where((t) => !t.added.isBefore(since)).toList()
      ..sort((a, b) => b.added.compareTo(a.added));
    return [for (final track in recent) track.id];
  }
}

/// [TagWriter] double: records each write, or fails with [failure].
class FakeTagWriter implements TagWriter {
  FakeTagWriter({this.failure});

  /// Thrown by every [write] when set.
  TagWriteFailure? failure;

  /// Writes asked, in order.
  final writes = <(LibraryTrack, TagEdit)>[];

  @override
  Future<LibraryTrack> write(LibraryTrack track, TagEdit edit) async {
    writes.add((track, edit));
    if (failure case final failure?) throw failure;
    return edit.applyTo(track);
  }
}

/// [LibraryIndex] in memory.
class FakeLibraryIndex implements LibraryIndex {
  FakeLibraryIndex([List<LibraryTrack> tracks = const []])
    : stored = List.of(tracks);

  /// What is kept now.
  List<LibraryTrack> stored;

  /// Times the index was written.
  int writes = 0;

  @override
  Future<List<LibraryTrack>> libraryIndex() async => List.of(stored);

  @override
  Future<void> replaceLibraryIndex(List<LibraryTrack> tracks) async {
    writes++;
    stored = List.of(tracks);
  }
}
