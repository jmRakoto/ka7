import 'package:flutter/material.dart';
import 'package:ka7_core/ka7_core.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/ka7_page.dart';
import '../player/player_controller.dart';
import 'album_cover.dart';
import 'album_screen.dart';
import 'song.dart';
import 'song_tile.dart';

/// One artist: its albums, then all its tracks.
class ArtistScreen extends StatelessWidget {
  const ArtistScreen({
    super.key,
    required this.artist,
    required this.songs,
    required this.player,
    required this.songOf,
    this.artwork,
    this.onAddToPlaylist,
  });

  /// Adds songs to a playlist the user picks; null: not offered.
  final void Function(List<Song> songs)? onAddToPlaylist;

  final ArtistGroup artist;

  /// Its tracks, in [artist]'s order.
  final List<Song> songs;
  final PlayerController player;

  /// The song of each track, to open an album.
  final Map<LibraryTrack, Song> songOf;
  final ImageProvider Function(String artwork)? artwork;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final albums = [
      for (final album in albumsOf(artist.tracks))
        if (!album.hasNoName) album,
    ];
    return Scaffold(
      body: Ka7Page(
        title: artist.name ?? l10n.unknownArtist,
        showBack: true,
        children: [
          Text(
            l10n.artistCounts(artist.albumCount, artist.trackCount),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          PlayButtons(
            player: player,
            songs: songs,
            onAddToPlaylist: onAddToPlaylist,
          ),
          if (albums.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(l10n.musicAlbums, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final album in albums)
              ListTile(
                key: ValueKey(('artist-album', album.title)),
                contentPadding: const EdgeInsets.fromLTRB(4, 2, 0, 2),
                leading: AlbumCover(
                  size: 48,
                  image: switch ((album.artwork, artwork)) {
                    (final cover?, final artwork?) => artwork(cover),
                    _ => null,
                  },
                ),
                title: Text(album.title!),
                subtitle: Text(
                  [
                    if (album.year case final year?) '$year',
                    l10n.trackCount(album.trackCount),
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AlbumScreen(
                      album: album,
                      songs: songsOf(album.tracks, songOf),
                      player: player,
                      artwork: artwork,
                      onAddToPlaylist: onAddToPlaylist,
                    ),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 20),
          Text(l10n.musicTracks, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (i, song) in songs.indexed)
            SongTile(
              key: ValueKey(('artist-song', song.info.id)),
              song: song,
              artwork: artwork,
              onPlay: () => playSongs(player, songs, start: i),
              onPlayNext: () => player.playNext(song.track),
              onEnqueue: () => player.enqueue(song.track),
              onAddToPlaylist: switch (onAddToPlaylist) {
                final add? => () => add([song]),
                null => null,
              },
            ),
        ],
      ),
    );
  }
}
