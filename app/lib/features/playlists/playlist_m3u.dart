import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_store/ka7_store.dart';

import '../music/song.dart';
import '../player/track.dart';

/// Where M3U8 playlists are written and read, and the real file paths
/// they need (Android addresses are not paths).
abstract interface class PlaylistFiles {
  /// The folder playlists go to (full path); null when the user cancels.
  Future<String?> folder();

  /// Writes [text] as [fileName] in [folder]; what to show the user.
  Future<String> write(String folder, String fileName, String text);

  /// The file path of each of [locations] (paths, or Android addresses);
  /// one not found is left out.
  Future<Map<String, String>> realPaths(List<String> locations);

  /// A playlist file the user picks; null when cancelled.
  Future<PickedPlaylist?> pick();
}

/// A playlist file read: its name, its text, and its folder when known
/// (not on Android, where the picker hands over a copy).
typedef PickedPlaylist = ({String name, String text, String? folder});

/// Where a track is now, as the player would open it.
typedef Locate = Future<String?> Function(Track track);

/// What an export did.
typedef Exported = ({String shown, int songs, int absolute, int missing});

/// [name] as a file name: no character a system refuses.
String playlistFileName(String name) {
  final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_').trim();
  return '${safe.isEmpty ? 'Ka7' : safe}.m3u8';
}

/// [tracks] written as `<name>.m3u8` in [folder]; songs no longer found
/// are left out. [info] gives the artist of a song, by its path.
Future<Exported> exportPlaylist({
  required String name,
  required List<PlaylistTrack> tracks,
  required String folder,
  required PlaylistFiles files,
  Locate? locate,
  Map<String, PickableTrack> info = const {},
}) async {
  final addresses = [
    for (final track in tracks)
      await locate?.call(Track.ofPlaylist(track)) ?? track.path,
  ];
  final real = await files.realPaths(addresses.nonNulls.toSet().toList());
  final entries = <M3uEntry>[];
  for (final (i, track) in tracks.indexed) {
    final path = real[addresses[i]];
    if (path == null) continue;
    entries.add(
      M3uEntry(
        location: path,
        title: track.title,
        artist: info[track.path]?.artist,
      ),
    );
  }
  final written = writeM3u(entries, folder: folder);
  final shown = await files.write(folder, playlistFileName(name), written.text);
  return (
    shown: shown,
    songs: entries.length,
    absolute: written.absolute,
    missing: tracks.length - entries.length,
  );
}

/// What an import did: the list made (null when nothing was found).
typedef Imported = ({String? name, int songs, int missing});

/// [picked] made into a new playlist of the songs of [music] it names,
/// in its order; named after the file (« (2) » when taken).
Future<Imported> importPlaylist({
  required PickedPlaylist picked,
  required List<PickableTrack> music,
  required Ka7Store store,
  required PlaylistFiles files,
  Locate? locate,
}) async {
  final entries = readM3u(picked.text);
  final addresses = [
    for (final song in music)
      await locate?.call(Track.ofPlaylist(song.track)) ?? song.track.path,
  ];
  final real = await files.realPaths(addresses.nonNulls.toSet().toList());
  final byPath = <String, PlaylistTrack>{
    for (final (i, song) in music.indexed) ?real[addresses[i]]: song.track,
  };
  final found = matchM3u(entries, byPath, folder: picked.folder).nonNulls;
  final songs = found.toList();
  final missing = entries.length - songs.length;
  if (songs.isEmpty) return (name: null, songs: 0, missing: missing);
  final base = _withoutExtension(picked.name);
  final taken = {for (final p in await store.playlists()) p.name};
  var name = base;
  for (var n = 2; taken.contains(name); n++) {
    name = '$base ($n)';
  }
  final id = await store.createPlaylist(name);
  await store.addAllToPlaylist(id, songs);
  return (name: name, songs: songs.length, missing: missing);
}

String _withoutExtension(String file) {
  final dot = file.lastIndexOf('.');
  final base = (dot > 0 ? file.substring(0, dot) : file).trim();
  return base.isEmpty ? 'Ka7' : base;
}
