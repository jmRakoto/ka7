import 'natural_order.dart';

/// A sound or video file found in a folder the user picked.
final class MediaFile {
  const MediaFile({required this.path, required this.name});

  /// What the player opens: a path, or a `content://` address on Android.
  final String path;

  /// Its file name, with the extension.
  final String name;

  /// The name without its extension.
  String get title {
    final dot = name.lastIndexOf('.');
    return dot <= 0 ? name : name.substring(0, dot);
  }

  bool get isVideo => _video.contains(_extension(name));
}

const _audio = {'mp3', 'm4a', 'aac', 'flac', 'ogg', 'oga', 'opus', 'wav'};
const _video = {'mp4', 'm4v', 'webm', 'mkv', 'mov', 'avi'};

String _extension(String name) {
  final dot = name.lastIndexOf('.');
  return dot <= 0 ? '' : name.substring(dot + 1).toLowerCase();
}

/// Whether a file of this name can be played.
bool isPlayable(String name) {
  final extension = _extension(name);
  return _audio.contains(extension) || _video.contains(extension);
}

/// Playable files only, by path as a person sorts them: numbers by value
/// (2 before 10), without case or accents; a subfolder's files stay
/// together.
List<MediaFile> playableSorted(Iterable<MediaFile> files) {
  final keyed = [
    for (final file in files)
      if (isPlayable(file.name)) (file, naturalPieces(file.path)),
  ]..sort((a, b) => comparePieces(a.$2, b.$2));
  return [for (final (file, _) in keyed) file];
}
