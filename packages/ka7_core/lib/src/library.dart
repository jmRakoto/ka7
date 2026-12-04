/// Whether Ka7 may read the music of the device.
enum LibraryAccess {
  granted,
  denied,

  /// Nothing to ask: desktop folders are read without a permission.
  notNeeded,
}

/// One sound file of the music library: the device's music, Ka7's or not.
final class LibraryTrack {
  const LibraryTrack({
    required this.id,
    required this.title,
    required this.format,
    required this.location,
    required this.added,
    this.artist,
    this.album,
    this.trackNumber,
    this.year,
    this.duration,
    this.artwork,
    this.fromKa7 = false,
  });

  /// Stable key: MediaStore id on Android, path on desktop.
  final String id;
  final String title;

  /// Null when the file names none: shown as « Artiste inconnu ».
  final String? artist;
  final String? album;
  final int? trackNumber;
  final int? year;
  final Duration? duration;

  /// Lower-case extension: `mp3`, `m4a`, `flac`…
  final String format;

  /// What the player opens: a path, or a `content://` address on Android.
  final String location;

  /// Cover image (path or address); null when the file has none.
  final String? artwork;

  /// When the file came on the device.
  final DateTime added;

  /// Downloaded by Ka7.
  final bool fromKa7;

  /// A copy with the given fields changed (null keeps a field: to clear a
  /// tag, see `TagEdit.applyTo`).
  LibraryTrack copyWith({
    String? title,
    String? artist,
    String? album,
    int? trackNumber,
    int? year,
    Duration? duration,
    String? format,
    String? location,
    String? artwork,
    DateTime? added,
    bool? fromKa7,
  }) => LibraryTrack(
    id: id,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    album: album ?? this.album,
    trackNumber: trackNumber ?? this.trackNumber,
    year: year ?? this.year,
    duration: duration ?? this.duration,
    format: format ?? this.format,
    location: location ?? this.location,
    artwork: artwork ?? this.artwork,
    added: added ?? this.added,
    fromKa7: fromKa7 ?? this.fromKa7,
  );

  List<Object?> get _fields => [
    id,
    title,
    artist,
    album,
    trackNumber,
    year,
    duration,
    format,
    location,
    artwork,
    added,
    fromKa7,
  ];

  @override
  bool operator ==(Object other) {
    if (other is! LibraryTrack) return false;
    final mine = _fields, theirs = other._fields;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_fields);

  @override
  String toString() => 'LibraryTrack($id, $title, $artist, $album, $format)';
}

/// Where the music library comes from: MediaStore on Android, folders and
/// ffprobe on desktop.
abstract interface class LibrarySource {
  /// The current state, without asking the user.
  Future<LibraryAccess> access();

  /// Asks the user when needed; the state after their answer.
  Future<LibraryAccess> requestAccess();

  /// Every track. While access is denied, only what the source can still
  /// see: Ka7's own files on Android 10+, nothing in the test double.
  Future<List<LibraryTrack>> tracks();
}
