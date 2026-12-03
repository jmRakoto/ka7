import 'package:ka7_core/ka7_core.dart';
import 'package:test/test.dart';

// Real ffprobe answers (ffmpeg 8), shortened.
const _mp3Json = {
  'streams': [
    {
      'index': 0,
      'codec_type': 'audio',
      'disposition': {'attached_pic': 0},
    },
    {
      'index': 1,
      'codec_type': 'video',
      'disposition': {'attached_pic': 1},
      'tags': {'comment': 'Other'},
    },
  ],
  'format': {
    'duration': '3.000000',
    'tags': {'title': 'T', 'ARTIST': 'A', 'track': '3/12', 'date': '1977'},
  },
};
const _opusJson = {
  'streams': [
    {
      'index': 0,
      'codec_type': 'audio',
      'disposition': {'attached_pic': 0},
      'tags': {'encoder': 'Lavc63 libopus', 'TITLE': 'T', 'artist': 'A'},
    },
  ],
  'format': {'duration': '3.006500'},
};
const _mp4Json = {
  'streams': [
    {
      'index': 0,
      'codec_type': 'video',
      'disposition': {'attached_pic': 0},
    },
    {
      'index': 1,
      'codec_type': 'audio',
      'disposition': {'attached_pic': 0},
    },
  ],
  'format': {
    'duration': '3.000000',
    'tags': {'title': 'V'},
  },
};

const _edit = TagEdit(
  title: 'Ravorona',
  artist: 'Mahaleo',
  album: 'Volume 1',
  trackNumber: 3,
  year: 1977,
);

const _metadata = [
  '-metadata', 'title=Ravorona', //
  '-metadata', 'artist=Mahaleo',
  '-metadata', 'album=Volume 1',
  '-metadata', 'track=3',
  '-metadata', 'date=1977',
];

void main() {
  group('ProbedFile', () {
    test('reads duration, tags, covers of an MP3', () {
      final file = ProbedFile.fromJson(_mp3Json);
      expect(file.duration, const Duration(seconds: 3));
      expect(file.tags, {
        'title': 'T',
        'artist': 'A',
        'track': '3/12',
        'date': '1977',
      });
      expect(file.covers, 1);
      expect(file.videoStreams, 0);
    });

    test('reads the tags of an Opus sound stream', () {
      final file = ProbedFile.fromJson(_opusJson);
      expect(file.tags['title'], 'T');
      expect(file.tags['artist'], 'A');
      expect(file.duration, const Duration(microseconds: 3006500));
    });

    test('counts the pictures of a video that are not covers', () {
      final file = ProbedFile.fromJson(_mp4Json);
      expect(file.videoStreams, 1);
      expect(file.covers, 0);
    });

    test('no duration when ffprobe gives none', () {
      expect(ProbedFile.fromJson(const {'format': {}}).duration, isNull);
    });
  });

  group('tagWriteArgs', () {
    List<String> args(String format, TagEdit edit, ProbedFile probed) =>
        tagWriteArgs(
          input: '/m/a.$format',
          output: '/m/.a.ka7.$format',
          format: format,
          edit: edit,
          probed: probed,
        );

    test('MP3: copies every stream, tags in ID3v2.3 (Android reads it)', () {
      expect(args('mp3', _edit, ProbedFile.fromJson(_mp3Json)), [
        '-y', '-loglevel', 'error', '-i', '/m/a.mp3', //
        '-map', '0', '-c', 'copy', '-map_metadata', '0',
        ..._metadata,
        '-id3v2_version', '3',
        '/m/.a.ka7.mp3',
      ]);
    });

    test('a missing tag is written empty, which clears it', () {
      final written = args(
        'm4a',
        const TagEdit(title: 'Raha'),
        const ProbedFile(),
      );
      expect(written, containsAllInOrder(['-metadata', 'artist=']));
      expect(written, containsAllInOrder(['-metadata', 'track=']));
      expect(written, containsAllInOrder(['-metadata', 'date=']));
    });

    test('FLAC, Ogg, Opus: the year as YEAR too (Android reads it)', () {
      for (final format in ['flac', 'ogg', 'opus']) {
        final written = args(format, _edit, ProbedFile.fromJson(_opusJson));
        expect(
          written,
          containsAllInOrder(['-metadata', 'year=1977']),
          reason: format,
        );
      }
      expect(
        args('mp3', _edit, ProbedFile.fromJson(_mp3Json)),
        isNot(contains('year=1977')),
      );
    });

    test('Ogg and Opus: the tags of the sound stream too', () {
      for (final format in ['ogg', 'opus']) {
        final written = args(format, _edit, ProbedFile.fromJson(_opusJson));
        expect(
          written,
          containsAllInOrder(['-metadata:s:a:0', 'title=Ravorona']),
          reason: format,
        );
        expect(written, contains('-metadata'), reason: format);
      }
    });

    test('removing the cover keeps sound and video, not covers', () {
      final written = args(
        'mp4',
        const TagEdit(title: 'V', artwork: RemoveArtwork()),
        ProbedFile.fromJson(_mp4Json),
      );
      expect(written.sublist(0, 13), [
        '-y', '-loglevel', 'error', '-i', '/m/a.mp4', //
        '-map', '0:a', '-map', '0:V?', '-map', '0:s?', '-c', 'copy',
      ]);
    });

    test('a new cover follows the video and is marked as cover', () {
      final written = args(
        'mp4',
        const TagEdit(title: 'V', artwork: ReplaceArtwork('/i/c.jpg')),
        ProbedFile.fromJson(_mp4Json),
      );
      expect(written.sublist(0, 17), [
        '-y', '-loglevel', 'error', '-i', '/m/a.mp4', '-i', '/i/c.jpg', //
        '-map', '0:a', '-map', '0:V?', '-map', '0:s?', '-map', '1',
        '-c', 'copy',
      ]);
      expect(written, containsAllInOrder(['-disposition:v:1', 'attached_pic']));
    });

    test('a new cover in an MP3 is its first picture', () {
      final written = args(
        'mp3',
        const TagEdit(title: 'T', artwork: ReplaceArtwork('/i/c.png')),
        ProbedFile.fromJson(_mp3Json),
      );
      expect(written, containsAllInOrder(['-disposition:v:0', 'attached_pic']));
    });

    test('Ogg and Opus: removing the cover clears its tag', () {
      final written = args(
        'opus',
        const TagEdit(title: 'T', artwork: RemoveArtwork()),
        ProbedFile.fromJson(_opusJson),
      );
      expect(
        written,
        containsAllInOrder(['-metadata:s:a:0', 'METADATA_BLOCK_PICTURE=']),
      );
    });

    test('Ogg and Opus: a new cover cannot be written', () {
      for (final format in ['ogg', 'opus']) {
        expect(
          () => args(
            format,
            const TagEdit(title: 'T', artwork: ReplaceArtwork('/i/c.jpg')),
            ProbedFile.fromJson(_opusJson),
          ),
          throwsA(
            isA<TagWriteFailure>().having(
              (f) => f.reason,
              'reason',
              TagWriteError.unsupportedFormat,
            ),
          ),
        );
      }
    });
  });

  group('tagMismatch', () {
    const original = ProbedFile(duration: Duration(seconds: 200), covers: 1);
    ProbedFile written(Map<String, String> tags, {int covers = 1}) =>
        ProbedFile(
          duration: const Duration(seconds: 200, milliseconds: 20),
          tags: tags,
          covers: covers,
        );
    const good = {
      'title': 'Ravorona',
      'artist': 'Mahaleo',
      'album': 'Volume 1',
      'track': '3/12',
      'date': '1977-01-01',
    };

    test('none when the file reads as asked', () {
      expect(
        tagMismatch(
          _edit,
          format: 'mp3',
          original: original,
          written: written(good),
        ),
        isNull,
      );
    });

    test('a tag that reads differently', () {
      expect(
        tagMismatch(
          _edit,
          format: 'mp3',
          original: original,
          written: written({...good, 'artist': 'Mahale'}),
        ),
        contains('artist'),
      );
    });

    test('a tag that should be gone', () {
      expect(
        tagMismatch(
          const TagEdit(title: 'Ravorona'),
          format: 'mp3',
          original: original,
          written: written({'title': 'Ravorona', 'album': 'Volume 1'}),
        ),
        contains('album'),
      );
    });

    test('a different length', () {
      expect(
        tagMismatch(
          _edit,
          format: 'mp3',
          original: original,
          written: ProbedFile(
            duration: const Duration(seconds: 100),
            tags: good,
            covers: 1,
          ),
        ),
        contains('duration'),
      );
    });

    test('no length read', () {
      expect(
        tagMismatch(
          _edit,
          format: 'mp3',
          original: original,
          written: ProbedFile(tags: good, covers: 1),
        ),
        contains('duration'),
      );
    });

    test('the cover: kept, removed, replaced', () {
      String? cover(ArtworkEdit artwork, int covers) => tagMismatch(
        TagEdit(
          title: 'Ravorona',
          artist: 'Mahaleo',
          album: 'Volume 1',
          trackNumber: 3,
          year: 1977,
          artwork: artwork,
        ),
        format: 'mp3',
        original: original,
        written: written(good, covers: covers),
      );
      expect(cover(const KeepArtwork(), 0), contains('cover'));
      expect(cover(const RemoveArtwork(), 1), contains('cover'));
      expect(cover(const RemoveArtwork(), 0), isNull);
      expect(cover(const ReplaceArtwork('/c.jpg'), 1), isNull);
      expect(cover(const ReplaceArtwork('/c.jpg'), 2), contains('cover'));
    });
  });
}
