import 'package:flutter/material.dart';
import 'package:ka7_core/ka7_core.dart';

import '../../l10n/app_localizations.dart';

/// A square cover; a neutral tile with a disc when there is none or it
/// does not load.
class AlbumCover extends StatelessWidget {
  const AlbumCover({super.key, this.image, this.size});

  final ImageProvider? image;

  /// Null: as wide as it may be.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tile = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.album_outlined, color: scheme.onSurfaceVariant),
      ),
    );
    final cover = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: AspectRatio(
        aspectRatio: 1,
        child: switch (image) {
          final image? => Image(
            image: image,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => tile,
          ),
          null => tile,
        },
      ),
    );
    return size == null
        ? cover
        : SizedBox.square(dimension: size, child: cover);
  }
}

/// An album in a grid: cover, name, artist; a tap opens it.
class AlbumCard extends StatelessWidget {
  const AlbumCard({
    super.key,
    required this.album,
    required this.onOpen,
    this.artwork,
  });

  final AlbumGroup album;
  final VoidCallback onOpen;
  final ImageProvider Function(String artwork)? artwork;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AlbumCover(
              image: switch ((album.artwork, artwork)) {
                (final cover?, final artwork?) => artwork(cover),
                _ => null,
              },
            ),
            const SizedBox(height: 6),
            Text(
              album.title ?? l10n.albumNoName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
            Text(
              album.artist ?? l10n.unknownArtist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// [albums] in rows of [columns], one child each: built as they scroll in.
List<Widget> albumRows(
  List<AlbumGroup> albums, {
  required int columns,
  required void Function(AlbumGroup album) onOpen,
  ImageProvider Function(String artwork)? artwork,
}) => [
  for (var i = 0; i < albums.length; i += columns)
    Padding(
      key: ValueKey(('albums', i)),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var j = i; j < i + columns; j++)
            Expanded(
              child: j < albums.length
                  ? AlbumCard(
                      album: albums[j],
                      artwork: artwork,
                      onOpen: () => onOpen(albums[j]),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    ),
];
