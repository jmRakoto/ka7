/// M3U8 playlists: a text file that lists where each song is, so a playlist
/// can go to another player or device without copying any song.
library;

/// One song of an M3U8 playlist.
final class M3uEntry {
  const M3uEntry({
    required this.location,
    required this.title,
    this.artist,
    this.duration,
  });

  /// A path (full, or relative to the playlist's folder) as written.
  final String location;
  final String title;
  final String? artist;
  final Duration? duration;
}

/// [entries] as an M3U8 file kept in [folder] (a full path).
///
/// A song inside the folder that holds [folder] (`Music` for
/// `Music/Playlists`) is written relative to [folder]: copy that folder
/// anywhere and the playlist still finds it. Anything else (memory card,
/// another drive, outside it) keeps its full path, counted in `absolute`.
({String text, int absolute}) writeM3u(
  List<M3uEntry> entries, {
  required String folder,
}) {
  final windows = _isWindows(folder);
  final separator = windows ? r'\' : '/';
  final home = _segments(folder);
  var absolute = 0;
  final out = StringBuffer('#EXTM3U\n');
  for (final entry in entries) {
    final name = switch (entry.artist) {
      final artist? when artist.trim().isNotEmpty => '$artist - ${entry.title}',
      _ => entry.title,
    }.replaceAll(RegExp(r'[\r\n]+'), ' ');
    final seconds = entry.duration?.inSeconds ?? -1;
    final relative = _relative(_segments(entry.location), home, windows);
    if (relative == null) absolute++;
    out
      ..write('#EXTINF:$seconds,$name\n')
      ..write(relative?.join(separator) ?? entry.location)
      ..write('\n');
  }
  return (text: out.toString(), absolute: absolute);
}

/// The songs of an M3U8 (or M3U) file, in order, locations as written
/// (a `file://` address read as its path).
List<M3uEntry> readM3u(String text) {
  final entries = <M3uEntry>[];
  ({int seconds, String name})? info;
  final extinf = RegExp(r'^#EXTINF:\s*(-?\d+)[^,]*,(.*)$');
  for (final raw in text.replaceFirst('\uFEFF', '').split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#')) {
      if (extinf.firstMatch(line) case final match?) {
        info = (seconds: int.parse(match[1]!), name: match[2]!.trim());
      }
      continue;
    }
    final location = _fromFileUri(line);
    final file = _segments(location).lastOrNull ?? location;
    final dot = file.lastIndexOf('.');
    entries.add(
      M3uEntry(
        location: location,
        title: switch (info?.name) {
          final name? when name.isNotEmpty => name,
          _ => dot > 0 ? file.substring(0, dot) : file,
        },
        duration: switch (info?.seconds) {
          final s? when s >= 0 => Duration(seconds: s),
          _ => null,
        },
      ),
    );
    info = null;
  }
  return entries;
}

/// The song of [byPath] (full paths) each entry stands for, or null when
/// none on this device: first its own path (relative to [folder] when
/// known), then the song whose path ends the same way the longest (a
/// playlist copied with its music elsewhere), without case.
List<T?> matchM3u<T>(
  List<M3uEntry> entries,
  Map<String, T> byPath, {
  String? folder,
}) {
  final candidates = [
    for (final MapEntry(:key, :value) in byPath.entries)
      (segments: _lower(_segments(key)), value: value),
  ];
  final exact = {
    for (final candidate in candidates)
      candidate.segments.join('/'): candidate.value,
  };
  return [
    for (final entry in entries) _match(entry, candidates, exact, folder),
  ];
}

T? _match<T>(
  M3uEntry entry,
  List<({List<String> segments, T value})> candidates,
  Map<String, T> exact,
  String? folder,
) {
  final own = _segments(entry.location);
  final full = _isAbsolute(entry.location)
      ? own
      : folder == null
      ? null
      : _normalize([..._segments(folder), ...own]);
  if (full != null) {
    if (exact[_lower(full).join('/')] case final value?) return value;
  }
  final tail = _lower([
    for (final part in _normalize(own))
      if (part != '..') part,
  ]);
  if (tail.isEmpty) return null;
  T? best;
  var longest = 0;
  for (final candidate in candidates) {
    final shared = _sharedEnd(candidate.segments, tail);
    if (shared > longest) {
      longest = shared;
      best = candidate.value;
    }
  }
  return best;
}

/// How many last segments [a] and [b] have in common.
int _sharedEnd(List<String> a, List<String> b) {
  var n = 0;
  while (n < a.length &&
      n < b.length &&
      a[a.length - 1 - n] == b[b.length - 1 - n]) {
    n++;
  }
  return n;
}

/// [file] relative to [folder] when inside the folder that holds it; null
/// otherwise.
List<String>? _relative(List<String> file, List<String> folder, bool windows) {
  if (folder.isEmpty) return null;
  String key(String part) => windows ? part.toLowerCase() : part;
  final parent = folder.length - 1;
  if (file.length <= parent) return null;
  for (var i = 0; i < parent; i++) {
    if (key(file[i]) != key(folder[i])) return null;
  }
  var shared = parent;
  while (shared < folder.length &&
      shared < file.length - 1 &&
      key(file[shared]) == key(folder[shared])) {
    shared++;
  }
  return [
    for (var i = shared; i < folder.length; i++) '..',
    ...file.sublist(shared),
  ];
}

bool _isWindows(String path) =>
    RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path) || path.startsWith(r'\\');

bool _isAbsolute(String path) => path.startsWith('/') || _isWindows(path);

/// The parts of a path, `/` or `\`; a Windows drive stays as its first.
List<String> _segments(String path) => [
  for (final part in path.split(RegExp(r'[\\/]')))
    if (part.isNotEmpty) part,
];

/// `.` dropped, `..` taking the part before it away when there is one.
List<String> _normalize(List<String> parts) {
  final out = <String>[];
  for (final part in parts) {
    if (part == '.') continue;
    if (part == '..' && out.isNotEmpty && out.last != '..') {
      out.removeLast();
    } else {
      out.add(part);
    }
  }
  return out;
}

List<String> _lower(List<String> parts) => [
  for (final part in parts) part.toLowerCase(),
];

String _fromFileUri(String line) {
  if (!line.toLowerCase().startsWith('file://')) return line;
  final path = Uri.decodeComponent(Uri.parse(line).path);
  // file:///C:/Music/a.mp3 → C:/Music/a.mp3
  return RegExp(r'^/[A-Za-z]:/').hasMatch(path) ? path.substring(1) : path;
}
