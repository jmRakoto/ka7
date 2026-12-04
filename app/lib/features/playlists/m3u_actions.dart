import 'package:flutter/material.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_store/ka7_store.dart';

import '../../l10n/app_localizations.dart';
import '../music/song.dart';
import 'add_to_playlist.dart' show trackOfFile;
import 'playlist_m3u.dart';

/// The tracks of [playlist] as exported: a folder list as its folder holds
/// it now.
Future<List<PlaylistTrack>> tracksToExport(
  UserPlaylist playlist,
  Ka7Store store,
  Future<List<MediaFile>> Function(String folder)? listFolder,
) async => switch (playlist.folder) {
  final folder? => [
    for (final file in await listFolder?.call(folder) ?? const <MediaFile>[])
      trackOfFile(file),
  ],
  null => await store.playlistTracks(playlist.id),
};

/// Exports each of [playlists] (one folder asked once) and says how it went.
Future<void> exportPlaylists(
  BuildContext context, {
  required List<UserPlaylist> playlists,
  required Ka7Store store,
  required PlaylistFiles files,
  Future<List<MediaFile>> Function(String folder)? listFolder,
  Locate? locate,
  List<PickableTrack> music = const [],
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  final folder = await files.folder();
  if (folder == null) return;
  final info = {for (final song in music) song.track.path: song};
  var absolute = 0, missing = 0;
  String? shown;
  try {
    for (final playlist in playlists) {
      final done = await exportPlaylist(
        name: playlist.name,
        tracks: await tracksToExport(playlist, store, listFolder),
        folder: folder,
        files: files,
        locate: locate,
        info: info,
      );
      shown = done.shown;
      absolute += done.absolute;
      missing += done.missing;
    }
  } on Object {
    say(l10n.playlistSaveFailed);
    return;
  }
  final where = shown ?? folder;
  say(
    [
      if (playlists.length == 1)
        l10n.playlistSaved(where)
      else
        l10n.playlistsSaved(
          playlists.length,
          where.substring(0, where.lastIndexOf('/').clamp(0, where.length)),
        ),
      if (absolute > 0) l10n.exportAbsolute(absolute),
      if (missing > 0) l10n.tracksNotFound(missing),
    ].join(' '),
  );
}

/// Makes a list from an M3U8 the user picks; says how it went. True when
/// a list was made.
Future<bool> importM3u(
  BuildContext context, {
  required Ka7Store store,
  required PlaylistFiles files,
  required List<PickableTrack> music,
  Locate? locate,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  final Imported done;
  try {
    final picked = await files.pick();
    if (picked == null) return false;
    done = await importPlaylist(
      picked: picked,
      music: music,
      store: store,
      files: files,
      locate: locate,
    );
  } on Object {
    say(l10n.playlistReadFailed);
    return false;
  }
  final name = done.name;
  if (name == null) {
    say(l10n.importNothingFound);
    return false;
  }
  say(
    [
      l10n.playlistImported(name, done.songs),
      if (done.missing > 0) l10n.tracksNotFound(done.missing),
    ].join(' '),
  );
  return true;
}
