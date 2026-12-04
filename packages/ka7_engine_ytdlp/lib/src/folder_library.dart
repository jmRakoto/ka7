import 'dart:convert';
import 'dart:io';

import 'package:ka7_core/ka7_core.dart';

import 'ytdlp_extractor.dart' show RunProcess;

/// A file found in a folder, with when it last changed.
typedef FoundFile = ({String path, DateTime modified});

/// Every file under [folder], subfolders included; none when it is not
/// there or cannot be read.
Future<List<FoundFile>> listFolder(String folder) async {
  final found = <FoundFile>[];
  try {
    await for (final entity in Directory(
      folder,
    ).list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      try {
        found.add((path: entity.path, modified: await entity.lastModified()));
      } on FileSystemException {
        continue; // Gone or unreadable meanwhile.
      }
    }
  } on FileSystemException {
    return found;
  }
  return found;
}

/// The music of the folders chosen in Settings (desktop): every playable
/// file, its tags read by ffprobe, a few at a time.
final class FolderLibrarySource implements LibrarySource {
  FolderLibrarySource({
    required this.folders,
    required this.ffprobe,
    required this.run,
    this.listFiles = listFolder,
    this.ka7Folders,
    this.parallel = 4,
  });

  /// The folders read, asked at each read (they change in Settings).
  final List<String> Function() folders;

  /// Where ffprobe is; null while the engine is not installed.
  final Future<String?> Function() ffprobe;
  final RunProcess run;
  final Future<List<FoundFile>> Function(String folder) listFiles;

  /// Where Ka7 files its downloads: what is there came with Ka7.
  final List<String> Function()? ka7Folders;

  /// ffprobe runs at once at most.
  final int parallel;

  /// Desktop folders are read without a permission.
  @override
  Future<LibraryAccess> access() async => LibraryAccess.notNeeded;

  @override
  Future<LibraryAccess> requestAccess() async => LibraryAccess.notNeeded;

  @override
  Future<List<LibraryTrack>> tracks() async {
    final files = <String, FoundFile>{};
    for (final folder in folders()) {
      for (final file in await listFiles(folder)) {
        if (isPlayable(_name(file.path))) {
          files.putIfAbsent(file.path, () => file);
        }
      }
    }
    final probe = await ffprobe();
    final ka7 = ka7Folders?.call() ?? const [];
    final found = files.values.toList();
    final tracks = List<LibraryTrack?>.filled(found.length, null);
    var next = 0;
    var usable = probe != null;
    Future<void> worker() async {
      while (next < found.length) {
        final i = next++;
        final file = found[i];
        ProbedFile? probed;
        if (usable) {
          try {
            probed = await _probe(probe!, file.path);
          } on ProcessException {
            usable = false; // ffprobe gone: the rest by their names.
          }
        }
        tracks[i] = trackOf(
          file,
          probed,
          fromKa7: ka7.any((folder) => _inside(file.path, folder)),
        );
      }
    }

    await Future.wait([
      for (var i = 0; i < parallel && i < found.length; i++) worker(),
    ]);
    return [for (final track in tracks) ?track];
  }

  /// Null when ffprobe cannot read it.
  Future<ProbedFile?> _probe(String ffprobe, String path) async {
    final result = await run(ffprobe, [
      '-v', 'error', '-show_entries', //
      'format=duration:format_tags:stream=index,codec_type'
          ':stream_disposition=attached_pic:stream_tags',
      '-of', 'json', path,
    ]);
    if (result.exitCode != 0) return null;
    try {
      return ProbedFile.fromJson(
        jsonDecode('${result.stdout}') as Map<String, Object?>,
      );
    } on FormatException {
      return null;
    }
  }
}

/// [file] as a track of the library: its tags when [probed], else its
/// name for a title.
LibraryTrack trackOf(
  FoundFile file,
  ProbedFile? probed, {
  bool fromKa7 = false,
}) {
  final name = _name(file.path);
  final dot = name.lastIndexOf('.');
  final tags = probed?.tags ?? const {};
  String? tag(String key) {
    final value = tags[key]?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  return LibraryTrack(
    id: file.path,
    title: tag('title') ?? (dot > 0 ? name.substring(0, dot) : name),
    artist: tag('artist') ?? tag('album_artist'),
    album: tag('album'),
    trackNumber: _leadingNumber(tag('track') ?? tag('tracknumber')),
    year: _leadingNumber(tag('date') ?? tag('year')),
    duration: probed?.duration,
    format: dot > 0 ? name.substring(dot + 1).toLowerCase() : '',
    location: file.path,
    // The picture inside the file: read out of it when shown.
    artwork: (probed?.covers ?? 0) > 0 ? file.path : null,
    added: file.modified,
    fromKa7: fromKa7,
  );
}

/// `3/12` → 3, `1974-05-01` → 1974; null when it starts with no number.
int? _leadingNumber(String? text) => switch (text) {
  final text? => int.tryParse(RegExp(r'^\s*(\d+)').firstMatch(text)?[1] ?? ''),
  null => null,
};

String _name(String path) => path.split(RegExp(r'[/\\]')).last;

bool _inside(String path, String folder) {
  final base = folder.endsWith('/') || folder.endsWith(r'\')
      ? folder
      : '$folder${Platform.pathSeparator}';
  return path.startsWith(base);
}
