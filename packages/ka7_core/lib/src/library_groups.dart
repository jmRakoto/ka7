import 'library.dart';
import 'natural_order.dart';
import 'plain_text.dart';
import 'search_channels.dart';

export 'natural_order.dart' show naturalCompare;

/// The artist a track is filed under: a guest after « feat. », « ft. » or
/// « featuring » goes with the main artist; null when unknown.
String? mainArtist(String? artist) {
  if (artist == null) return null;
  final main = artist.split(_featuring).first.trim();
  return main.isEmpty ? null : main;
}

final _featuring = RegExp(
  r'\s*[(\[]?\b(?:feat\.?|ft\.|featuring)(?=\s)',
  caseSensitive: false,
);

/// Tracks of one artist (the main one: see [mainArtist]).
final class ArtistGroup {
  ArtistGroup._(this.name, this.tracks);

  /// As the first of its tracks writes it; null for « Artiste inconnu ».
  final String? name;

  /// By title (see [tracksSorted]).
  final List<LibraryTrack> tracks;

  bool get isUnknown => name == null;
  int get trackCount => tracks.length;

  /// Albums with a name.
  int get albumCount => {
    for (final track in tracks)
      if (_named(track.album) case final album?) plainText(album),
  }.length;

  Duration get duration => _total(tracks);
}

/// Tracks of one album of one artist.
final class AlbumGroup {
  AlbumGroup._(this.title, this.artist, this.tracks);

  /// As the first of its tracks writes it; null for tracks without one.
  final String? title;

  /// Its main artist; null when unknown.
  final String? artist;

  /// In the order of their numbers, then by title.
  final List<LibraryTrack> tracks;

  bool get hasNoName => title == null;
  int get trackCount => tracks.length;
  Duration get duration => _total(tracks);

  /// The year most of its tracks give (the latest on a tie); null if none.
  int? get year {
    final counts = <int, int>{};
    for (final track in tracks) {
      if (track.year case final year?) {
        counts[year] = (counts[year] ?? 0) + 1;
      }
    }
    int? best;
    for (final MapEntry(key: year, value: count) in counts.entries) {
      if (best == null ||
          count > counts[best]! ||
          (count == counts[best]! && year > best)) {
        best = year;
      }
    }
    return best;
  }

  /// The cover of its first track that has one.
  String? get artwork => tracks
      .map((track) => track.artwork)
      .firstWhere((artwork) => artwork != null, orElse: () => null);
}

/// One group per artist, by name as a person sorts them (numbers by value,
/// without case or accents), « Artiste inconnu » last.
List<ArtistGroup> artistsOf(Iterable<LibraryTrack> tracks) {
  final groups = <String?, List<LibraryTrack>>{};
  final names = <String?, String?>{};
  for (final track in tracks) {
    final name = mainArtist(track.artist);
    final key = name == null ? null : plainText(name);
    names.putIfAbsent(key, () => name);
    groups.putIfAbsent(key, () => []).add(track);
  }
  return [
    for (final MapEntry(:key, :value) in groups.entries)
      ArtistGroup._(names[key], tracksSorted(value)),
  ]..sort((a, b) => _lastWhenNull(a.name, b.name));
}

/// One group per album name and main artist (the same name by two artists
/// is two albums), by name then artist, albums without a name last.
List<AlbumGroup> albumsOf(Iterable<LibraryTrack> tracks) {
  final groups = <(String?, String?), List<LibraryTrack>>{};
  final shown = <(String?, String?), (String?, String?)>{};
  for (final track in tracks) {
    final title = _named(track.album);
    final artist = mainArtist(track.artist);
    final key = (
      title == null ? null : plainText(title),
      artist == null ? null : plainText(artist),
    );
    shown.putIfAbsent(key, () => (title, artist));
    groups.putIfAbsent(key, () => []).add(track);
  }
  return [
    for (final MapEntry(:key, :value) in groups.entries)
      AlbumGroup._(shown[key]!.$1, shown[key]!.$2, _byNumber(value)),
  ]..sort((a, b) {
    final byTitle = _lastWhenNull(a.title, b.title);
    return byTitle != 0 ? byTitle : _lastWhenNull(a.artist, b.artist);
  });
}

/// By title, as a person sorts them.
List<LibraryTrack> tracksSorted(Iterable<LibraryTrack> tracks) =>
    [...tracks]..sort((a, b) => naturalCompare(a.title, b.title));

/// The tracks holding every word of [query] in their title, artist or
/// album, in their order; all of them for an empty query.
List<LibraryTrack> searchTracks(Iterable<LibraryTrack> tracks, String query) =>
    [
      for (final track in tracks)
        if (holdsWords(
          '${track.title} ${track.artist ?? ''} ${track.album ?? ''}',
          query,
        ))
          track,
    ];

/// The artists holding every word of [query] in their name, in their
/// order; all of them for an empty query.
List<ArtistGroup> searchArtists(Iterable<ArtistGroup> artists, String query) =>
    [
      for (final artist in artists)
        if (holdsWords(artist.name ?? '', query)) artist,
    ];

/// The albums holding every word of [query] in their name or their
/// artist's, in their order; all of them for an empty query.
List<AlbumGroup> searchAlbums(Iterable<AlbumGroup> albums, String query) => [
  for (final album in albums)
    if (holdsWords('${album.title ?? ''} ${album.artist ?? ''}', query)) album,
];

List<LibraryTrack> _byNumber(List<LibraryTrack> tracks) =>
    [...tracks]..sort((a, b) {
      final x = a.trackNumber, y = b.trackNumber;
      if (x != null && y != null && x != y) return x.compareTo(y);
      if (x != null && y == null) return -1;
      if (x == null && y != null) return 1;
      return naturalCompare(a.title, b.title);
    });

String? _named(String? name) {
  final trimmed = name?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

int _lastWhenNull(String? a, String? b) => switch ((a, b)) {
  (null, null) => 0,
  (null, _) => 1,
  (_, null) => -1,
  (final x?, final y?) => naturalCompare(x, y),
};

Duration _total(List<LibraryTrack> tracks) => tracks.fold(
  Duration.zero,
  (sum, track) => sum + (track.duration ?? Duration.zero),
);
