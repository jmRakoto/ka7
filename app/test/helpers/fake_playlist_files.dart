import 'package:ka7/features/playlists/playlist_m3u.dart';

/// Playlist files in memory: a chosen folder, the files written, the real
/// path of each address, the file the user picks.
class FakePlaylistFiles implements PlaylistFiles {
  FakePlaylistFiles({
    this.chosen = '/music/Playlists',
    this.paths = const {},
    this.picked,
  });

  /// What [folder] answers; null: the user cancels.
  String? chosen;
  Map<String, String> paths;
  PickedPlaylist? picked;

  /// File name → text.
  final written = <String, String>{};
  var folders = 0;

  @override
  Future<String?> folder() async {
    folders++;
    return chosen;
  }

  @override
  Future<String> write(String folder, String fileName, String text) async {
    written[fileName] = text;
    return '$folder/$fileName';
  }

  @override
  Future<Map<String, String>> realPaths(List<String> locations) async => {
    for (final location in locations) location: ?paths[location],
  };

  @override
  Future<PickedPlaylist?> pick() async => picked;
}
