import 'package:ka7_core/ka7_core.dart';
import 'package:test/test.dart';

LibraryTrack _track({String format = 'mp3', String? artwork = '/c.jpg'}) =>
    LibraryTrack(
      id: '1',
      title: 'Old',
      artist: 'Someone',
      album: 'Album',
      trackNumber: 2,
      year: 2001,
      duration: const Duration(minutes: 3),
      format: format,
      location: '/music/old.$format',
      artwork: artwork,
      added: DateTime.utc(2026, 1, 1),
    );

void main() {
  test('an edit sets every tag and keeps the file fields', () {
    final edited = const TagEdit(
      title: 'New',
      artist: 'Mahaleo',
      album: 'Volume 1',
      trackNumber: 5,
      year: 1977,
    ).applyTo(_track());
    expect(
      edited,
      _track().copyWith(
        title: 'New',
        artist: 'Mahaleo',
        album: 'Volume 1',
        trackNumber: 5,
        year: 1977,
      ),
    );
  });

  test('a null tag in an edit clears it', () {
    final edited = const TagEdit(title: 'New').applyTo(_track());
    expect(edited.artist, isNull);
    expect(edited.album, isNull);
    expect(edited.trackNumber, isNull);
    expect(edited.year, isNull);
  });

  test('the cover is kept, removed or replaced', () {
    expect(const TagEdit(title: 'x').applyTo(_track()).artwork, '/c.jpg');
    expect(
      const TagEdit(
        title: 'x',
        artwork: RemoveArtwork(),
      ).applyTo(_track()).artwork,
      isNull,
    );
    expect(
      const TagEdit(
        title: 'x',
        artwork: ReplaceArtwork('/new.png'),
      ).applyTo(_track(artwork: null)).artwork,
      '/new.png',
    );
  });

  test('tags can be edited in mp3, m4a, mp4, ogg, opus and flac', () {
    for (final format in ['mp3', 'm4a', 'mp4', 'ogg', 'opus', 'flac']) {
      expect(canEditTags(_track(format: format)), isTrue, reason: format);
    }
  });

  test('tags cannot be edited in other formats', () {
    for (final format in ['wav', 'aac', 'webm', '']) {
      expect(canEditTags(_track(format: format)), isFalse, reason: format);
    }
  });

  test('a failure tells its reason and the tool message', () {
    const failure = TagWriteFailure(TagWriteError.verifyFailed, 'bad length');
    expect(failure.toString(), 'TagWriteFailure(verifyFailed): bad length');
  });
}
