import 'package:flutter/services.dart';
import 'package:ka7_core/ka7_core.dart';

/// The phone's music, read from MediaStore by `LibraryChannel.kt`.
///
/// Without the permission Android still shows Ka7 its own files (Android
/// 10+), so [tracks] then gives only what Ka7 downloaded.
class AndroidLibrarySource implements LibrarySource {
  AndroidLibrarySource([
    this._channel = const MethodChannel('mg.rakoto.ka7/library'),
  ]);

  final MethodChannel _channel;

  @override
  Future<LibraryAccess> access() async =>
      _access(await _channel.invokeMethod<String>('access'));

  /// Shows the system question; once refused for good, opens Ka7's page in
  /// the system settings instead (the question no longer shows).
  @override
  Future<LibraryAccess> requestAccess() async =>
      _access(await _channel.invokeMethod<String>('request'));

  @override
  Future<List<LibraryTrack>> tracks() async {
    try {
      final rows = await _channel.invokeListMethod<Map>('tracks') ?? const [];
      return [for (final row in rows) _track(row.cast<String, Object?>())];
    } on PlatformException {
      return const []; // Android 7 to 9 without access: nothing readable.
    }
  }

  /// The cover at [address] (a track's `artwork`), as image bytes; null
  /// when the album has none.
  Future<Uint8List?> artwork(String address) async {
    try {
      return await _channel.invokeMethod<Uint8List>('artwork', {
        'address': address,
        'size': 512,
      });
    } on PlatformException {
      return null;
    }
  }
}

LibraryAccess _access(String? answer) =>
    answer == 'granted' ? LibraryAccess.granted : LibraryAccess.denied;

LibraryTrack _track(Map<String, Object?> row) {
  final name = row['name']! as String;
  final dot = name.lastIndexOf('.');
  return LibraryTrack(
    id: row['id']! as String,
    title: _text(row['title']) ?? (dot > 0 ? name.substring(0, dot) : name),
    artist: _text(row['artist']),
    album: _text(row['album']),
    // MediaStore counts discs in thousands: 2003 is disc 2, track 3.
    trackNumber: _positive(row['track'], (n) => n % 1000),
    year: _positive(row['year'], (n) => n),
    duration: _positive(row['durationMs'], (ms) => Duration(milliseconds: ms)),
    format: dot > 0 ? name.substring(dot + 1).toLowerCase() : '',
    location: row['location']! as String,
    artwork: _text(row['artwork']),
    added: DateTime.fromMillisecondsSinceEpoch(
      (row['added']! as int) * 1000,
      isUtc: true,
    ),
    fromKa7: row['fromKa7'] == true,
  );
}

/// MediaStore says `<unknown>` for a missing artist or album.
String? _text(Object? value) => switch (value) {
  final String text when text.trim().isNotEmpty && text != '<unknown>' => text,
  _ => null,
};

/// MediaStore says 0 for an unknown number.
T? _positive<T>(Object? value, T Function(int n) of) => switch (value) {
  final int n when n > 0 && of(n) != 0 => of(n),
  _ => null,
};
