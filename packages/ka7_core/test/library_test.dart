import 'package:ka7_core/ka7_core.dart';
import 'package:test/test.dart';

final _added = DateTime.utc(2026, 12, 1, 9);

LibraryTrack _track() => LibraryTrack(
  id: '42',
  title: 'Ravorona',
  artist: 'Mahaleo',
  album: 'Volume 1',
  trackNumber: 3,
  year: 1977,
  duration: const Duration(minutes: 4, seconds: 12),
  format: 'mp3',
  location: 'content://media/external/audio/media/42',
  artwork: '/covers/42.jpg',
  added: _added,
  fromKa7: true,
);

void main() {
  test('two tracks with the same fields are equal', () {
    expect(_track(), _track());
    expect(_track().hashCode, _track().hashCode);
  });

  test('a track differs when any field differs', () {
    final base = _track();
    for (final other in [
      LibraryTrack(
        id: '43',
        title: base.title,
        format: base.format,
        location: base.location,
        added: base.added,
        artist: base.artist,
        album: base.album,
        trackNumber: base.trackNumber,
        year: base.year,
        duration: base.duration,
        artwork: base.artwork,
        fromKa7: base.fromKa7,
      ),
      base.copyWith(title: 'Raha'),
      base.copyWith(artist: 'Rossy'),
      base.copyWith(album: 'Volume 2'),
      base.copyWith(trackNumber: 4),
      base.copyWith(year: 1978),
      base.copyWith(duration: const Duration(minutes: 1)),
      base.copyWith(format: 'flac'),
      base.copyWith(location: '/music/a.mp3'),
      base.copyWith(artwork: '/covers/other.jpg'),
      base.copyWith(added: _added.add(const Duration(days: 1))),
      base.copyWith(fromKa7: false),
    ]) {
      expect(other, isNot(base), reason: '$other');
    }
  });

  test('a copy keeps the fields it is not given', () {
    final copy = _track().copyWith(title: 'Raha');
    expect(copy.title, 'Raha');
    expect(copy.copyWith(title: 'Ravorona'), _track());
  });

  test('a track with few tags leaves them null and is not from Ka7', () {
    final track = LibraryTrack(
      id: '/music/a.ogg',
      title: 'a',
      format: 'ogg',
      location: '/music/a.ogg',
      added: _added,
    );
    expect(track.artist, isNull);
    expect(track.album, isNull);
    expect(track.duration, isNull);
    expect(track.artwork, isNull);
    expect(track.fromKa7, isFalse);
  });
}
