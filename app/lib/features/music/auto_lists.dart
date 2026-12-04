import 'package:flutter/material.dart';
import 'package:ka7_core/ka7_core.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/ka7_page.dart';
import '../player/player_controller.dart';
import 'album_screen.dart';
import 'song.dart';
import 'song_tile.dart';

/// The lists that fill up by themselves, from what was listened to.
enum AutoList { mostPlayed, recentlyAdded, recentlyPlayed }

/// A song of an automatic list; [plays] only in « Les plus écoutés ».
typedef AutoEntry = ({Song song, int? plays});

/// [list] as it is now, among [songs] (a track no longer there is left
/// out).
Future<List<AutoEntry>> autoListOf(
  AutoList list, {
  required PlayStats stats,
  required List<Song> songs,
  required DateTime now,
}) async {
  final byId = <String, Song>{};
  for (final song in songs) {
    byId.putIfAbsent(song.track.statsId, () => song);
  }
  return switch (list) {
    AutoList.mostPlayed => [
      for (final count in await stats.mostPlayed())
        if (byId[count.trackId] case final song?)
          (song: song, plays: count.count),
    ],
    AutoList.recentlyAdded => [
      for (final id in await stats.recentlyAdded(now: now))
        if (byId[id] case final song?) (song: song, plays: null),
    ],
    AutoList.recentlyPlayed => [
      for (final id in await stats.recentlyPlayed())
        if (byId[id] case final song?) (song: song, plays: null),
    ],
  };
}

extension AutoListText on AutoList {
  String name(AppLocalizations l10n) => switch (this) {
    AutoList.mostPlayed => l10n.autoMostPlayed,
    AutoList.recentlyAdded => l10n.autoRecentlyAdded,
    AutoList.recentlyPlayed => l10n.autoRecentlyPlayed,
  };

  String empty(AppLocalizations l10n) => switch (this) {
    AutoList.mostPlayed => l10n.autoMostPlayedEmpty,
    AutoList.recentlyAdded => l10n.autoRecentlyAddedEmpty,
    AutoList.recentlyPlayed => l10n.autoRecentlyPlayedEmpty,
  };

  IconData get icon => switch (this) {
    AutoList.mostPlayed => Icons.trending_up,
    AutoList.recentlyAdded => Icons.library_add_outlined,
    AutoList.recentlyPlayed => Icons.history,
  };
}

/// One automatic list: worked out when it opens, played, not edited.
class AutoListScreen extends StatefulWidget {
  const AutoListScreen({
    super.key,
    required this.list,
    required this.load,
    required this.player,
    this.thumbnail,
    this.artwork,
  });

  final AutoList list;
  final Future<List<AutoEntry>> Function() load;
  final PlayerController player;
  final ImageProvider Function(String videoId)? thumbnail;
  final ImageProvider Function(String artwork)? artwork;

  @override
  State<AutoListScreen> createState() => _AutoListScreenState();
}

class _AutoListScreenState extends State<AutoListScreen> {
  late final Future<List<AutoEntry>> _entries = widget.load();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: FutureBuilder(
        future: _entries,
        builder: (context, snapshot) {
          final entries = snapshot.data ?? const <AutoEntry>[];
          final songs = [for (final entry in entries) entry.song];
          return Ka7Page(
            title: widget.list.name(l10n),
            showBack: true,
            children: [
              PlayButtons(player: widget.player, songs: songs),
              const SizedBox(height: 12),
              if (!snapshot.hasData)
                const SizedBox.shrink()
              else if (entries.isEmpty)
                EmptyState(widget.list.empty(l10n))
              else
                for (final (i, entry) in entries.indexed)
                  SongTile(
                    key: ValueKey(('auto', entry.song.info.id)),
                    song: entry.song,
                    thumbnail: widget.thumbnail,
                    artwork: widget.artwork,
                    number: entry.plays == null ? null : i + 1,
                    plays: entry.plays,
                    onPlay: () => playSongs(widget.player, songs, start: i),
                    onPlayNext: () => widget.player.playNext(entry.song.track),
                    onEnqueue: () => widget.player.enqueue(entry.song.track),
                  ),
            ],
          );
        },
      ),
    );
  }
}
