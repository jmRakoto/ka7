import 'package:ka7_core/ka7_core.dart';
import 'package:test/test.dart';

const _music = '/storage/emulated/0/Music';

void main() {
  group('writeM3u', () {
    test('a header, then each song with its length and name', () {
      final written = writeM3u([
        const M3uEntry(
          location: '$_music/Ka7/Mahaleo/Ravorona.mp3',
          title: 'Ravorona',
          artist: 'Mahaleo',
          duration: Duration(seconds: 252, milliseconds: 600),
        ),
        const M3uEntry(location: '$_music/Iarivo.flac', title: 'Iarivo'),
      ], folder: '$_music/Playlists');

      expect(written.text, '''
#EXTM3U
#EXTINF:252,Mahaleo - Ravorona
../Ka7/Mahaleo/Ravorona.mp3
#EXTINF:-1,Iarivo
../Iarivo.flac
''');
      expect(written.absolute, 0);
    });

    test('a song in the playlist folder itself: its name', () {
      final written = writeM3u([
        const M3uEntry(location: '$_music/Playlists/a.mp3', title: 'a'),
      ], folder: '$_music/Playlists');

      expect(written.text, contains('\na.mp3\n'));
    });

    test('outside the folder holding the playlist folder: full path', () {
      final written = writeM3u([
        const M3uEntry(
          location: '/storage/1A2B-3C4D/Mozika/Hira.mp3',
          title: 'Hira',
        ),
        const M3uEntry(
          location: '/storage/emulated/0/Download/x.mp3',
          title: 'x',
        ),
      ], folder: '$_music/Playlists');

      expect(written.text, contains('\n/storage/1A2B-3C4D/Mozika/Hira.mp3\n'));
      expect(written.text, contains('\n/storage/emulated/0/Download/x.mp3\n'));
      expect(written.absolute, 2);
    });

    test('Windows: backslashes, and another drive stays full', () {
      final written = writeM3u([
        const M3uEntry(location: r'C:\Users\me\Music\Ka7\a.mp3', title: 'a'),
        const M3uEntry(location: r'D:\Zik\b.mp3', title: 'b'),
      ], folder: r'C:\Users\me\Music\Playlists');

      expect(written.text, contains('\n..\\Ka7\\a.mp3\n'));
      expect(written.text, contains('\nD:\\Zik\\b.mp3\n'));
      expect(written.absolute, 1);
    });

    test('a line break in a name does not break the file', () {
      final written = writeM3u([
        const M3uEntry(location: '$_music/a.mp3', title: 'Two\nlines'),
      ], folder: '$_music/Playlists');

      expect(written.text, contains('#EXTINF:-1,Two lines\n'));
    });
  });

  group('readM3u', () {
    test('each location in order, with its #EXTINF name', () {
      final entries = readM3u('''
\uFEFF#EXTM3U\r
#EXTINF:252,Mahaleo - Ravorona\r
../Ka7/Mahaleo/Ravorona.mp3\r
\r
# a comment
/storage/1A2B-3C4D/Hira.mp3
file:///home/me/Music/Dama%20-%20Iarivo.flac
''');

      expect(
        [for (final e in entries) e.location],
        [
          '../Ka7/Mahaleo/Ravorona.mp3',
          '/storage/1A2B-3C4D/Hira.mp3',
          '/home/me/Music/Dama - Iarivo.flac',
        ],
      );
      expect(entries.first.title, 'Mahaleo - Ravorona');
      expect(entries.first.duration, const Duration(seconds: 252));
      expect(entries[1].title, 'Hira');
    });

    test('nothing in it: no entries', () {
      expect(readM3u('#EXTM3U\n'), isEmpty);
    });
  });

  group('matchM3u', () {
    final songs = {
      '$_music/Ka7/Mahaleo/Ravorona.mp3': 'ravorona',
      '$_music/Dama/Iarivo.flac': 'iarivo',
      '/storage/1A2B-3C4D/Mozika/Hira.mp3': 'hira',
    };

    M3uEntry at(String location) => M3uEntry(location: location, title: '');

    test('relative to the playlist folder, when known', () {
      expect(
        matchM3u(
          [at('../Ka7/Mahaleo/Ravorona.mp3')],
          songs,
          folder: '$_music/Playlists',
        ),
        ['ravorona'],
      );
    });

    test('a full path: that file', () {
      expect(matchM3u([at('/storage/1A2B-3C4D/Mozika/Hira.mp3')], songs), [
        'hira',
      ]);
    });

    test('copied elsewhere: found by the end of its path', () {
      expect(
        matchM3u(
          [
            at('../Ka7/Mahaleo/Ravorona.mp3'),
            at(r'C:\Users\me\Music\Dama\Iarivo.flac'),
            at('/media/usb/Mozika/Hira.mp3'),
          ],
          songs,
          folder: '/somewhere/else',
        ),
        ['ravorona', 'iarivo', 'hira'],
      );
    });

    test('no folder known: by the end of its path too', () {
      expect(matchM3u([at('../Dama/Iarivo.flac')], songs), ['iarivo']);
    });

    test('the longest matching end wins', () {
      final two = {
        '/a/Mahaleo/Hira.mp3': 'mahaleo',
        '/a/Dama/Hira.mp3': 'dama',
      };
      expect(matchM3u([at('../Dama/Hira.mp3')], two), ['dama']);
    });

    test('without case: a memory card may change it', () {
      expect(matchM3u([at('../ka7/mahaleo/RAVORONA.MP3')], songs), [
        'ravorona',
      ]);
    });

    test('not on this device: null, in its place', () {
      expect(
        matchM3u([at('../Gone/Lost.mp3'), at('../Dama/Iarivo.flac')], songs),
        [null, 'iarivo'],
      );
    });
  });
}
