import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_store/ka7_store.dart';

import '../player/player_controller.dart';
import '../player/track.dart';

/// One track of the Musique tab: what it says about itself ([info], for
/// sorting and grouping) and what the player opens ([track]).
final class Song {
  Song._(this.info, this.track, this.history);

  /// A track of the device's music, opened where it is.
  factory Song.ofLibrary(LibraryTrack info) =>
      Song._(info, Track.ofLibrary(info), null);

  /// A file downloaded with Ka7, from the history: no artist known, its
  /// playlist as its album.
  factory Song.ofHistory(HistoryItem item) => Song._(
    LibraryTrack(
      id: item.path!,
      title: item.title,
      album: item.album,
      format: item.format.name,
      location: item.path!,
      added: item.at,
      fromKa7: true,
    ),
    Track.ofHistory(item),
    item,
  );

  final LibraryTrack info;
  final Track track;

  /// Where it came from when downloaded with Ka7 (thumbnail, playlists).
  final HistoryItem? history;

  /// As a playlist keeps it.
  PlaylistTrack get playlistTrack => switch (history) {
    final item? => PlaylistTrack.of(item),
    null => PlaylistTrack.ofLibrary(info),
  };

  /// What the track picker of a playlist shows and searches.
  PickableTrack get pickable => (
    track: playlistTrack,
    artist: info.artist,
    album: info.album,
    cover: info.artwork,
  );
}

/// A track offered by « Ajouter des titres »: what is kept, and what helps
/// find it.
typedef PickableTrack = ({
  PlaylistTrack track,
  String? artist,
  String? album,

  /// Its cover (`LibraryTrack.artwork`), if any.
  String? cover,
});

/// The songs whose info is in [infos], in that order.
List<Song> songsOf(Iterable<LibraryTrack> infos, Map<LibraryTrack, Song> by) =>
    [for (final info in infos) ?by[info]];

/// Plays [songs] from [start]; shuffled when asked, the first one kept.
Future<void> playSongs(
  PlayerController player,
  List<Song> songs, {
  int start = 0,
  bool shuffle = false,
}) async {
  if (songs.isEmpty) return;
  player.setShuffle(false);
  await player.playAll([for (final song in songs) song.track], start: start);
  if (shuffle) player.setShuffle(true);
}
