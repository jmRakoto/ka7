import 'package:flutter/material.dart';
import 'package:ka7_core/ka7_core.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/ka7_page.dart';
import '../player/player_controller.dart';
import '../preview/durations.dart';
import 'album_cover.dart';
import 'song.dart';
import 'song_tile.dart';

/// One album: cover, year, length, its tracks in order.
class AlbumScreen extends StatelessWidget {
  const AlbumScreen({
    super.key,
    required this.album,
    required this.songs,
    required this.player,
    this.artwork,
    this.onAddToPlaylist,
  });

  /// Adds songs to a playlist the user picks; null: not offered.
  final void Function(List<Song> songs)? onAddToPlaylist;

  final AlbumGroup album;

  /// Its tracks, in [album]'s order.
  final List<Song> songs;
  final PlayerController player;
  final ImageProvider Function(String artwork)? artwork;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final phone = MediaQuery.sizeOf(context).width < compactWidth;
    final facts = [
      if (album.year case final year?) '$year',
      l10n.trackCount(album.trackCount),
      if (album.duration > Duration.zero) span(album.duration),
    ].join(' · ');
    return Scaffold(
      body: Ka7Page(
        title: album.title ?? l10n.albumNoName,
        showBack: true,
        children: [
          Row(
            children: [
              AlbumCover(
                size: phone ? 96 : 140,
                image: switch ((album.artwork, artwork)) {
                  (final cover?, final artwork?) => artwork(cover),
                  _ => null,
                },
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      album.artist ?? l10n.unknownArtist,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(facts, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          PlayButtons(
            player: player,
            songs: songs,
            onAddToPlaylist: onAddToPlaylist,
          ),
          const SizedBox(height: 12),
          for (final (i, song) in songs.indexed)
            SongTile(
              key: ValueKey(('album-song', song.info.id)),
              song: song,
              number: song.info.trackNumber,
              inAlbum: true,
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

/// « Tout lire » and « Lecture aléatoire » for [songs]; « Ajouter à une
/// liste… » for all of them when [onAddToPlaylist] is given.
class PlayButtons extends StatelessWidget {
  const PlayButtons({
    super.key,
    required this.player,
    required this.songs,
    this.onAddToPlaylist,
  });

  final PlayerController player;
  final List<Song> songs;
  final void Function(List<Song> songs)? onAddToPlaylist;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton.icon(
          onPressed: songs.isEmpty ? null : () => playSongs(player, songs),
          icon: const Icon(Icons.play_arrow),
          label: Text(l10n.playAll),
        ),
        OutlinedButton.icon(
          onPressed: songs.isEmpty
              ? null
              : () => playSongs(player, songs, shuffle: true),
          icon: const Icon(Icons.shuffle),
          label: Text(l10n.shuffleAll),
        ),
        if (onAddToPlaylist case final add?)
          OutlinedButton.icon(
            onPressed: songs.isEmpty ? null : () => add(songs),
            icon: const Icon(Icons.playlist_add),
            label: Text(l10n.addToPlaylist),
          ),
      ],
    );
  }
}
