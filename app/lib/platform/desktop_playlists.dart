import 'dart:convert';
import 'dart:io';

import '../features/playlists/playlist_m3u.dart';

/// M3U8 playlists on a computer: written in a folder the user picks, read
/// from a file the user picks; every song already has a path.
class DesktopPlaylistFiles implements PlaylistFiles {
  DesktopPlaylistFiles({required this.chooseFolder, required this.chooseFile});

  /// Picks the folder playlists go to; null when cancelled.
  final Future<String?> Function() chooseFolder;

  /// Picks an `.m3u8` or `.m3u` file: its path, or null.
  final Future<String?> Function() chooseFile;

  @override
  Future<String?> folder() => chooseFolder();

  @override
  Future<String> write(String folder, String fileName, String text) async {
    final file = File('$folder${Platform.pathSeparator}$fileName');
    await file.writeAsString(text, flush: true);
    return file.path;
  }

  @override
  Future<Map<String, String>> realPaths(List<String> locations) async => {
    for (final location in locations)
      if (await File(location).exists()) location: location,
  };

  @override
  Future<PickedPlaylist?> pick() async {
    final path = await chooseFile();
    if (path == null) return null;
    final file = File(path);
    return (
      name: file.uri.pathSegments.last,
      text: utf8.decode(await file.readAsBytes(), allowMalformed: true),
      folder: file.parent.path,
    );
  }
}
