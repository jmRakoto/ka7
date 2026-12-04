import 'tag_writer.dart';

/// What ffprobe says of a file, as Ka7 needs it to write and check tags.
final class ProbedFile {
  const ProbedFile({
    this.duration,
    this.tags = const {},
    this.videoStreams = 0,
    this.covers = 0,
  });

  /// From `ffprobe -show_entries format=duration:format_tags:stream=index,
  /// codec_type:stream_disposition=attached_pic:stream_tags -of json`.
  factory ProbedFile.fromJson(Map<String, Object?> json) {
    final streams = [
      for (final stream in (json['streams'] as List?) ?? const [])
        (stream as Map).cast<String, Object?>(),
    ];
    bool isCover(Map<String, Object?> stream) =>
        (stream['disposition'] as Map?)?['attached_pic'] == 1;
    final pictures = streams.where((s) => s['codec_type'] == 'video');
    final sound = streams.where((s) => s['codec_type'] == 'audio').firstOrNull;
    final format = (json['format'] as Map?)?.cast<String, Object?>() ?? {};
    final seconds = double.tryParse('${format['duration']}');
    Map<String, String> lower(Object? tags) => {
      for (final MapEntry(:key, :value) in ((tags as Map?) ?? const {}).entries)
        '$key'.toLowerCase(): '$value',
    };
    return ProbedFile(
      duration: seconds == null
          ? null
          : Duration(microseconds: (seconds * 1e6).round()),
      tags: {...lower(sound?['tags']), ...lower(format['tags'])}
        ..remove('encoder'),
      videoStreams: pictures.where((s) => !isCover(s)).length,
      covers: pictures.where(isCover).length,
    );
  }

  final Duration? duration;

  /// Lower-case keys: the file's tags, then its first sound's (Ogg and Opus
  /// keep them there).
  final Map<String, String> tags;

  /// Pictures that are not covers (an MP4's video).
  final int videoStreams;

  /// Cover pictures (attached pictures).
  final int covers;
}

/// ffmpeg arguments writing [edit] from [input] into [output], without
/// re-encoding. Throws [TagWriteFailure] for a cover Ka7 cannot put in
/// [format] (Ogg, Opus).
List<String> tagWriteArgs({
  required String input,
  required String output,
  required String format,
  required TagEdit edit,
  required ProbedFile probed,
}) {
  final ogg = _oggFormats.contains(format);
  final artwork = edit.artwork;
  if (ogg && artwork is ReplaceArtwork) {
    throw const TagWriteFailure(
      TagWriteError.unsupportedFormat,
      'no cover in Ogg or Opus',
    );
  }
  final tags = [
    'title=${edit.title}',
    'artist=${edit.artist ?? ''}',
    'album=${edit.album ?? ''}',
    'track=${edit.trackNumber ?? ''}',
    'date=${edit.year ?? ''}',
    // Android reads the year of a Vorbis comment from YEAR only.
    if (_vorbisFormats.contains(format)) 'year=${edit.year ?? ''}',
  ];
  return [
    '-y', '-loglevel', 'error', '-i', input, //
    if (artwork case ReplaceArtwork(:final imagePath)) ...['-i', imagePath],
    ...switch (artwork) {
      // Ogg keeps its cover in a tag: every stream stays.
      KeepArtwork() => ['-map', '0'],
      _ when ogg => ['-map', '0'],
      // Sound, the video of a video file, subtitles: not the covers.
      RemoveArtwork() => ['-map', '0:a', '-map', '0:V?', '-map', '0:s?'],
      ReplaceArtwork() => [
        ...['-map', '0:a', '-map', '0:V?', '-map', '0:s?', '-map', '1'],
      ],
    },
    '-c', 'copy', '-map_metadata', '0', //
    for (final tag in tags) ...['-metadata', tag],
    if (ogg) ...[
      for (final tag in tags) ...['-metadata:s:a:0', tag],
      if (artwork is RemoveArtwork) ...[
        '-metadata:s:a:0',
        'METADATA_BLOCK_PICTURE=',
      ],
    ],
    if (artwork is ReplaceArtwork) ...[
      '-disposition:v:${probed.videoStreams}',
      'attached_pic',
    ],
    // Android's MediaStore reads the year of ID3v2.3 only (KA-17).
    if (format == 'mp3') ...['-id3v2_version', '3'],
    output,
  ];
}

const _oggFormats = {'ogg', 'opus'};

/// Tags in Vorbis comments.
const _vorbisFormats = {'flac', 'ogg', 'opus'};

/// Why the [written] file does not read as [edit] asked, or null when it
/// does (tags, cover, same duration as [original]).
String? tagMismatch(
  TagEdit edit, {
  required String format,
  required ProbedFile original,
  required ProbedFile written,
}) {
  final expected = {
    'title': edit.title,
    'artist': edit.artist,
    'album': edit.album,
    'track': edit.trackNumber?.toString(),
    'date': edit.year?.toString(),
  };
  for (final MapEntry(:key, :value) in expected.entries) {
    var read = written.tags[key] ?? '';
    // « 3/12 » is track 3; « 1977-01-01 » is 1977.
    if (key == 'track') read = read.split('/').first;
    if (key == 'date' && value != null && read.startsWith(value)) read = value;
    if (read != (value ?? '')) {
      return '$key: expected "${value ?? ''}", read "$read"';
    }
  }
  final before = original.duration, after = written.duration;
  if (before == null ||
      after == null ||
      (after - before).abs() > const Duration(milliseconds: 500)) {
    return 'duration: was $before, read $after';
  }
  if (_oggFormats.contains(format)) return null;
  final covers = switch (edit.artwork) {
    KeepArtwork() => original.covers,
    RemoveArtwork() => 0,
    ReplaceArtwork() => 1,
  };
  if (written.covers != covers) {
    return 'cover: expected $covers, read ${written.covers}';
  }
  return null;
}
