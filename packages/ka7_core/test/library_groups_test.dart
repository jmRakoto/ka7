import 'package:ka7_core/ka7_core.dart';
import 'package:test/test.dart';

final _added = DateTime(2026, 12, 1);

LibraryTrack _track(
  String title, {
  String? artist,
  String? album,
  int? number,
  int? year,
  int seconds = 0,
  String? artwork,
}) => LibraryTrack(
  id: '/music/$title.mp3',
  title: title,
  artist: artist,
  album: album,
  trackNumber: number,
  year: year,
  duration: seconds == 0 ? null : Duration(seconds: seconds),
  artwork: artwork,
  format: 'mp3',
  location: '/music/$title.mp3',
  added: _added,
);

List<String> _titles(Iterable<LibraryTrack> tracks) => [
  for (final t in tracks) t.title,
];

void main() {
  group('naturalCompare', () {
    test('numbers by value, without case or accents', () {
      final names = ['track 10', 'Élan', 'track 2', 'ali', 'Zebu'];

      names.sort(naturalCompare);

      expect(names, ['ali', 'Élan', 'track 2', 'track 10', 'Zebu']);
    });
  });

  group('mainArtist', () {
    test('« feat. » and its spellings go with the main artist', () {
      expect(mainArtist('Mahaleo feat. Dama'), 'Mahaleo');
      expect(mainArtist('Mahaleo ft. Dama'), 'Mahaleo');
      expect(mainArtist('Mahaleo Featuring Dama'), 'Mahaleo');
      expect(mainArtist('Mahaleo (feat. Dama)'), 'Mahaleo');
      expect(mainArtist('Mahaleo FEAT Dama'), 'Mahaleo');
    });

    test('a name holding « ft » inside a word stays whole', () {
      expect(mainArtist('Swift Band'), 'Swift Band');
      expect(mainArtist('Aftermath'), 'Aftermath');
    });

    test('no name, or only spaces: unknown', () {
      expect(mainArtist(null), isNull);
      expect(mainArtist('  '), isNull);
    });

    test('trims the name', () {
      expect(mainArtist('  Mahaleo  '), 'Mahaleo');
    });
  });

  group('artistsOf', () {
    test('one per artist, sorted without case or accents, unknown last', () {
      final artists = artistsOf([
        _track('a', artist: 'zanaka'),
        _track('b'),
        _track('c', artist: 'Écho'),
        _track('d', artist: 'Ambondrona'),
      ]);

      expect(
        [for (final a in artists) a.name],
        ['Ambondrona', 'Écho', 'zanaka', null],
      );
      expect(artists.last.isUnknown, isTrue);
    });

    test('the same artist in other cases or accents is one artist', () {
      final artists = artistsOf([
        _track('a', artist: 'Mahaleo'),
        _track('b', artist: 'MAHALEO'),
        _track('c', artist: 'Mahaléo feat. Dama'),
      ]);

      expect(artists, hasLength(1));
      expect(artists.single.name, 'Mahaleo');
      expect(artists.single.trackCount, 3);
    });

    test('counts albums (named ones) and tracks, adds up the time', () {
      final artist = artistsOf([
        _track('a', artist: 'Mahaleo', album: 'Zanaka', seconds: 200),
        _track('b', artist: 'Mahaleo', album: 'Zanaka', seconds: 100),
        _track('c', artist: 'Mahaleo', album: 'Hira', seconds: 60),
        _track('d', artist: 'Mahaleo'),
      ]).single;

      expect(artist.albumCount, 2);
      expect(artist.trackCount, 4);
      expect(artist.duration, const Duration(seconds: 360));
    });

    test('its tracks sorted by title', () {
      final artist = artistsOf([
        _track('Track 10', artist: 'X'),
        _track('track 2', artist: 'X'),
      ]).single;

      expect(_titles(artist.tracks), ['track 2', 'Track 10']);
    });

    test('nothing: no artist', () {
      expect(artistsOf([]), isEmpty);
    });
  });

  group('albumsOf', () {
    test('one per album and artist, sorted by name, no name last', () {
      final albums = albumsOf([
        _track('a', artist: 'Mahaleo', album: 'Zanaka'),
        _track('b', artist: 'Mahaleo', album: 'Ambiaty'),
        _track('c', artist: 'Mahaleo'),
        _track('d', artist: 'Dama', album: 'Zanaka'),
      ]);

      expect(
        [for (final a in albums) (a.title, a.artist)],
        [
          ('Ambiaty', 'Mahaleo'),
          ('Zanaka', 'Dama'),
          ('Zanaka', 'Mahaleo'),
          (null, 'Mahaleo'),
        ],
      );
      expect(albums.last.hasNoName, isTrue);
    });

    test('same name in other cases or accents: one album', () {
      final albums = albumsOf([
        _track('a', artist: 'Mahaleo', album: 'Hira Malagasy'),
        _track('b', artist: 'mahaleo', album: 'HIRA MALAGASY'),
      ]);

      expect(albums, hasLength(1));
      expect(albums.single.title, 'Hira Malagasy');
    });

    test('a guest « feat. » stays in the album of the main artist', () {
      final albums = albumsOf([
        _track('a', artist: 'Mahaleo', album: 'Zanaka'),
        _track('b', artist: 'Mahaleo feat. Dama', album: 'Zanaka'),
      ]);

      expect(albums.single.trackCount, 2);
    });

    test('tracks in the order of their numbers, then by title', () {
      final album = albumsOf([
        _track('Zaza', album: 'A', number: 10),
        _track('Voalohany', album: 'A', number: 1),
        _track('Faharoa', album: 'A', number: 2),
        _track('Tsy misy laharana', album: 'A'),
        _track('Ankoatra', album: 'A'),
      ]).single;

      expect(_titles(album.tracks), [
        'Voalohany',
        'Faharoa',
        'Zaza',
        'Ankoatra',
        'Tsy misy laharana',
      ]);
    });

    test('its year: the one most of its tracks give', () {
      final album = albumsOf([
        _track('a', album: 'A', number: 1, year: 2005),
        _track('b', album: 'A', number: 2, year: 1990),
        _track('c', album: 'A', number: 3, year: 1990),
        _track('d', album: 'A', number: 4),
      ]).single;

      expect(album.year, 1990);
    });

    test('a tie: the latest year', () {
      final album = albumsOf([
        _track('a', album: 'A', number: 1, year: 1990),
        _track('b', album: 'A', number: 2, year: 2005),
      ]).single;

      expect(album.year, 2005);
    });

    test('no year in its tracks: none', () {
      expect(albumsOf([_track('a', album: 'A')]).single.year, isNull);
    });

    test('total time and cover: the first track that has one', () {
      final album = albumsOf([
        _track('a', album: 'A', number: 1, seconds: 90),
        _track('b', album: 'A', number: 2, seconds: 30, artwork: '/b.jpg'),
        _track('c', album: 'A', number: 3, artwork: '/c.jpg'),
      ]).single;

      expect(album.duration, const Duration(minutes: 2));
      expect(album.artwork, '/b.jpg');
    });

    test('an unknown artist has its own albums', () {
      final albums = albumsOf([_track('a', album: 'A')]);

      expect(albums.single.artist, isNull);
    });
  });

  group('tracksSorted', () {
    test('by title, numbers by value, without case or accents', () {
      expect(
        _titles(
          tracksSorted([
            _track('Track 10'),
            _track('été'),
            _track('track 2'),
            _track('Bal'),
          ]),
        ),
        ['Bal', 'été', 'track 2', 'Track 10'],
      );
    });
  });

  group('searchTracks', () {
    final tracks = [
      _track('Tsy Ferana', artist: 'Erick Manana', album: 'Sélection'),
      _track('Hira', artist: 'Mahaleo', album: 'Zanaka'),
      _track('Lalana', artist: 'Dama'),
    ];

    test('every word, in the title, the artist or the album', () {
      expect(_titles(searchTracks(tracks, 'ferana')), ['Tsy Ferana']);
      expect(_titles(searchTracks(tracks, 'mahaleo')), ['Hira']);
      expect(_titles(searchTracks(tracks, 'selection erick')), ['Tsy Ferana']);
      expect(_titles(searchTracks(tracks, 'zanaka dama')), isEmpty);
    });

    test('an empty search keeps all, in their order', () {
      expect(_titles(searchTracks(tracks, '  ')), [
        'Tsy Ferana',
        'Hira',
        'Lalana',
      ]);
    });
  });

  group('searchArtists', () {
    final artists = artistsOf([
      _track('Tsy Ferana', artist: 'Erick Manana'),
      _track('Hira', artist: 'Mahaleo'),
      _track('Raha', artist: 'Mahaleo feat. Dama'),
      _track('Lalana'),
    ]);

    test('every word in the name, without case or accents', () {
      expect(
        [for (final a in searchArtists(artists, 'MANANA erick')) a.name],
        ['Erick Manana'],
      );
      expect(
        [for (final a in searchArtists(artists, 'mahaléo')) a.name],
        ['Mahaleo'],
      );
      expect(searchArtists(artists, 'hira'), isEmpty);
    });

    test('an empty search keeps all, the unknown artist last', () {
      expect(
        [for (final a in searchArtists(artists, ' ')) a.name],
        ['Erick Manana', 'Mahaleo', null],
      );
    });
  });

  group('searchAlbums', () {
    final albums = albumsOf([
      _track('Tsy Ferana', artist: 'Erick Manana', album: 'Sélection'),
      _track('Hira', artist: 'Mahaleo', album: 'Zanaka'),
      _track('Lalana', artist: 'Dama'),
    ]);

    test('every word, in the album\'s name or its artist', () {
      expect(
        [for (final a in searchAlbums(albums, 'selection')) a.title],
        ['Sélection'],
      );
      expect(
        [for (final a in searchAlbums(albums, 'mahaleo')) a.title],
        ['Zanaka'],
      );
      expect(
        [for (final a in searchAlbums(albums, 'zanaka mahaleo')) a.title],
        ['Zanaka'],
      );
      expect(searchAlbums(albums, 'hira'), isEmpty);
    });

    test('an empty search keeps all, in their order', () {
      expect(searchAlbums(albums, ''), albums);
    });
  });
}
