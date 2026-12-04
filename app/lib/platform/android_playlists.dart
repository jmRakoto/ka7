import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../features/playlists/playlist_m3u.dart';

/// M3U8 playlists on Android (`PlaylistChannel.kt`): always written to
/// `Music/Playlists`, where every music app finds them; the songs'
/// addresses turned into file paths there.
class AndroidPlaylistFiles implements PlaylistFiles {
  AndroidPlaylistFiles({
    required this.chooseFile,
    this.channel = const MethodChannel('mg.rakoto.ka7/playlists'),
  });

  final MethodChannel channel;

  /// Picks an `.m3u8` or `.m3u` file: the path of the copy Android hands
  /// over, or null.
  final Future<String?> Function() chooseFile;

  @override
  Future<String?> folder() => channel.invokeMethod<String>('folder');

  @override
  Future<String> write(String folder, String fileName, String text) async =>
      (await channel.invokeMethod<String>('write', {
        'name': fileName,
        'text': text,
      }))!;

  @override
  Future<Map<String, String>> realPaths(List<String> locations) async =>
      (await channel.invokeMapMethod<String, String>('realPaths', {
        'locations': locations,
      })) ??
      const {};

  /// Without its folder: only a copy is handed over (songs then found by
  /// the end of their paths).
  @override
  Future<PickedPlaylist?> pick() async {
    final path = await chooseFile();
    if (path == null) return null;
    final file = File(path);
    return (
      name: file.uri.pathSegments.last,
      text: utf8.decode(await file.readAsBytes(), allowMalformed: true),
      folder: null,
    );
  }
}
