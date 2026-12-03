import 'dart:async';

import 'library.dart';

/// Where the last read of the library is kept (the store, schema v10).
abstract interface class LibraryIndex {
  /// The library as last read; empty before the first read.
  Future<List<LibraryTrack>> libraryIndex();

  /// Makes [tracks] the whole index.
  Future<void> replaceLibraryIndex(List<LibraryTrack> tracks);
}

/// The music library the screens show: the index first, at once, then the
/// source read again in the background, which updates index and screens.
final class LibraryRepository {
  LibraryRepository({required this.source, required this.index});

  final LibrarySource source;
  final LibraryIndex index;

  final _changes = StreamController<List<LibraryTrack>>.broadcast();
  List<LibraryTrack>? _tracks;
  Future<void>? _reading;
  Future<void>? _readAgain;

  /// The tracks known now; null until the index is read.
  List<LibraryTrack>? get tracks => _tracks;

  /// Each new list of tracks: the index, then each read that changed it.
  Stream<List<LibraryTrack>> get changes => _changes.stream;

  /// Shows the index, then reads the source; done once the source is read.
  /// A failing source leaves the index as it was.
  Future<void> open() async {
    if (_tracks == null) _show(await index.libraryIndex());
    await refresh();
  }

  /// Reads the source again (after a download, a permission granted). One
  /// read at a time: asked during a read, one more read follows it.
  Future<void> refresh() {
    if (_reading case final reading?) {
      return _readAgain ??= reading.then((_) {
        _readAgain = null;
        return refresh();
      });
    }
    return _reading = _read().whenComplete(() => _reading = null);
  }

  /// [track] as it is now (its tags just rewritten), shown and kept at
  /// once, before the source is read again; unknown ids change nothing.
  Future<void> put(LibraryTrack track) async {
    final tracks = _tracks;
    if (tracks == null || !tracks.any((t) => t.id == track.id)) return;
    final changed = [for (final t in tracks) t.id == track.id ? track : t];
    await index.replaceLibraryIndex(changed);
    _show(changed);
  }

  Future<void> dispose() => _changes.close();

  Future<void> _read() async {
    final List<LibraryTrack> read;
    try {
      read = await source.tracks();
    } on Object {
      return; // The index stays; the next read may work.
    }
    if (_sameTracks(read, _tracks ?? const [])) return;
    await index.replaceLibraryIndex(read);
    _show(read);
  }

  void _show(List<LibraryTrack> tracks) {
    _tracks = List.unmodifiable(tracks);
    if (!_changes.isClosed) _changes.add(_tracks!);
  }
}

/// The same tracks, in any order (the index keeps them by id).
bool _sameTracks(List<LibraryTrack> a, List<LibraryTrack> b) {
  if (a.length != b.length) return false;
  final byId = {for (final track in b) track.id: track};
  return a.every((track) => byId[track.id] == track);
}
