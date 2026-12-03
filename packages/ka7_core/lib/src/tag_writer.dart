import 'library.dart';

/// What happens to the cover image.
sealed class ArtworkEdit {
  const ArtworkEdit();
}

/// The cover stays as it is.
final class KeepArtwork extends ArtworkEdit {
  const KeepArtwork();
}

/// The file loses its cover.
final class RemoveArtwork extends ArtworkEdit {
  const RemoveArtwork();
}

/// The cover becomes the image at [imagePath].
final class ReplaceArtwork extends ArtworkEdit {
  const ReplaceArtwork(this.imagePath);

  final String imagePath;
}

/// The tags the user saves in « Modifier les infos »; null clears a tag.
final class TagEdit {
  const TagEdit({
    required this.title,
    this.artist,
    this.album,
    this.trackNumber,
    this.year,
    this.artwork = const KeepArtwork(),
  });

  final String title;
  final String? artist;
  final String? album;
  final int? trackNumber;
  final int? year;
  final ArtworkEdit artwork;

  /// [track] as it reads once the edit is written.
  LibraryTrack applyTo(LibraryTrack track) => LibraryTrack(
    id: track.id,
    title: title,
    artist: artist,
    album: album,
    trackNumber: trackNumber,
    year: year,
    duration: track.duration,
    format: track.format,
    location: track.location,
    artwork: switch (artwork) {
      KeepArtwork() => track.artwork,
      RemoveArtwork() => null,
      ReplaceArtwork(:final imagePath) => imagePath,
    },
    added: track.added,
    fromKa7: track.fromKa7,
  );
}

/// Formats whose tags Ka7 can write.
const taggableFormats = {'mp3', 'm4a', 'mp4', 'ogg', 'opus', 'flac'};

/// Whether « Modifier les infos » can save [track].
bool canEditTags(LibraryTrack track) =>
    taggableFormats.contains(track.format.toLowerCase());

/// Why tags could not be written; the file is left untouched.
enum TagWriteError {
  /// Not one of [taggableFormats].
  unsupportedFormat,

  /// The file is gone.
  fileMissing,

  /// The user refused to let Ka7 change a file of another app (Android).
  permissionDenied,

  /// The written copy did not read back right; the original was kept.
  verifyFailed,

  /// ffmpeg or ffprobe is not installed.
  toolMissing,
  unknown,
}

/// Tags not written; [message] is the tool's own words.
final class TagWriteFailure implements Exception {
  const TagWriteFailure(this.reason, [this.message = '']);

  final TagWriteError reason;
  final String message;

  @override
  String toString() => 'TagWriteFailure(${reason.name}): $message';
}

/// Writes tags into a file without re-encoding it.
abstract interface class TagWriter {
  /// Writes [edit] into [track]'s file; the track as it reads afterwards.
  /// Throws [TagWriteFailure].
  Future<LibraryTrack> write(LibraryTrack track, TagEdit edit);
}
