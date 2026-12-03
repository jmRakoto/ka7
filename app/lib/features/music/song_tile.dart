import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/video_thumbnail.dart';
import '../preview/durations.dart';
import 'album_cover.dart';
import 'song.dart';

/// A track: picture, title, « Artiste · Album · Format », actions.
class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.onPlay,
    required this.onPlayNext,
    required this.onEnqueue,
    this.onAddToPlaylist,
    this.onEdit,
    this.onOpenAlbum,
    this.onOpenArtist,
    this.thumbnail,
    this.artwork,
    this.number,
    this.inAlbum = false,
    this.plays,
  });

  /// In « Les plus écoutés »: its rank ([number]) instead of the picture,
  /// and how many times it was listened to.
  final int? plays;

  final Song song;
  final VoidCallback onPlay;
  final VoidCallback onPlayNext;
  final VoidCallback onEnqueue;

  /// Null where the track cannot go in a playlist.
  final VoidCallback? onAddToPlaylist;

  /// « Modifier les infos », « Voir l'album », « Voir l'artiste »; each
  /// null where not offered.
  final VoidCallback? onEdit;
  final VoidCallback? onOpenAlbum;
  final VoidCallback? onOpenArtist;
  final ImageProvider Function(String videoId)? thumbnail;
  final ImageProvider Function(String artwork)? artwork;

  /// In an album's page: its number instead of the picture, and only its
  /// length and format below the title (artist and album are the page's).
  final bool inAlbum;
  final int? number;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final info = song.info;
    final history = song.history;
    final picture = switch ((history, thumbnail, info.artwork, artwork)) {
      (final item?, final thumbnail?, _, _) => VideoThumbnail(
        image: thumbnail(item.videoId),
        width: 64,
      ),
      (_, _, final cover?, final artwork?) => AlbumCover(
        image: artwork(cover),
        size: 48,
      ),
      _ => SizedBox(
        width: 64,
        child: Icon(
          song.track.video ? Icons.movie_outlined : Icons.music_note_outlined,
        ),
      ),
    };
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(4, 2, 0, 2),
      onTap: onPlay,
      leading: switch ((inAlbum || plays != null, number)) {
        (true, final number) => SizedBox(
          width: 32,
          child: Text(
            number == null ? '' : '$number',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall,
          ),
        ),
        _ => picture,
      },
      title: Text(info.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (plays case final plays?) ...[
            ?info.artist,
            l10n.playCount(plays),
          ] else if (inAlbum) ...[
            if (info.duration case final length?) clock(length),
          ] else ...[
            ?info.artist,
            ?info.album,
          ],
          if (plays == null) info.format.toUpperCase(),
        ].join(' · '),
        style: theme.textTheme.bodySmall,
      ),
      trailing: PopupMenuButton<_Action>(
        tooltip: l10n.actions,
        icon: const Icon(Icons.more_vert),
        onSelected: (action) => switch (action) {
          _Action.playNext => onPlayNext(),
          _Action.enqueue => onEnqueue(),
          _Action.addToPlaylist => onAddToPlaylist?.call(),
          _Action.edit => onEdit?.call(),
          _Action.album => onOpenAlbum?.call(),
          _Action.artist => onOpenArtist?.call(),
        },
        itemBuilder: (context) => [
          for (final (action, icon, text) in [
            (_Action.playNext, Icons.playlist_play, l10n.playNext),
            (_Action.enqueue, Icons.queue_music, l10n.enqueue),
            if (onAddToPlaylist != null)
              (_Action.addToPlaylist, Icons.playlist_add, l10n.addToPlaylist),
            if (onEdit != null)
              (_Action.edit, Icons.edit_outlined, l10n.editTags),
            if (onOpenAlbum != null)
              (_Action.album, Icons.album_outlined, l10n.openAlbum),
            if (onOpenArtist != null)
              (_Action.artist, Icons.person_outline, l10n.openArtist),
          ])
            PopupMenuItem(
              value: action,
              child: ListTile(leading: Icon(icon), title: Text(text)),
            ),
        ],
      ),
    );
  }
}

enum _Action { playNext, enqueue, addToPlaylist, edit, album, artist }
