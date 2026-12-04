import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_engine_explode/ka7_engine_explode.dart';
import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';
import 'package:ka7_store/ka7_store.dart';
import 'package:media_kit/media_kit.dart' show MediaKit;
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'features/player/player_controller.dart';
import 'features/player/audio_focus.dart';
import 'features/player/player_session.dart';
import 'platform/android_audio_focus.dart';
import 'features/player/position_slider.dart' show jump;
import 'features/player/track.dart';
import 'l10n/app_localizations.dart';
import 'features/player/media_kit_backend.dart';
import 'platform/android_background.dart';
import 'platform/android_ytdlp.dart';
import 'platform/desktop_notifier.dart';
import 'platform/desktop_open.dart';
import 'platform/bundled_libmpv.dart';
import 'platform/folder_media.dart';
import 'platform/media_store.dart';
import 'platform/open_url.dart';
import 'platform/shared_links.dart';
import 'platform/android_folders.dart';
import 'platform/android_library.dart';
import 'platform/android_playlists.dart';
import 'platform/desktop_playlists.dart';
import 'platform/android_tags.dart';
import 'platform/user_folders.dart';
import 'widgets/loaded_image.dart';
import 'settings/app_settings.dart';

/// This build's version, given by the packaging scripts
/// (`--dart-define=KA7_VERSION=…`); none in `flutter run`, so no update
/// check while developing.
String? get _appVersion =>
    switch (const String.fromEnvironment('KA7_VERSION')) {
      '' => null,
      final version => version,
    };

/// Where this build is published (`--dart-define=KA7_DISTRIBUTION=…`,
/// `github` when not given): a store build never looks for updates.
final _distribution = Distribution.parse(
  const String.fromEnvironment('KA7_DISTRIBUTION'),
);

/// The latest Ka7, pointing at the file of the running package (APK of this
/// processor, AppImage, .deb, .rpm, installer or zip) so that « Download
/// the update » starts the download instead of opening the release page.
Future<AppRelease?> _latestRelease() => fetchLatestRelease(
  package: installedPackage(
    os: Platform.operatingSystem,
    executable: Platform.resolvedExecutable,
    abi: Abi.current().toString(),
    environment: Platform.environment,
    exists: (path) => File(path).existsSync(),
  ),
);

/// YouTube's own picture of a video, 320×180.
ImageProvider _thumbnail(String videoId) =>
    NetworkImage('https://i.ytimg.com/vi/$videoId/mqdefault.jpg');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _player = _startPlayer();
  // Same folder as the CLI on desktop: one archive, one history.
  final support = await getApplicationSupportDirectory();
  final store = Ka7Store.open(File('${support.path}/ka7.sqlite'));
  runApp(
    Platform.isAndroid || Platform.isIOS
        ? await _mobile(store)
        : await _desktop(store, support),
  );
}

/// Whether this app can play; false on a Linux without libmpv.
var _player = false;

/// The player library: libmpv, bundled everywhere. On Linux, Ka7's own
/// (LGPL) by full path, never the system's (Ubuntu's is GPL); from source,
/// the system's.
bool _startPlayer() {
  try {
    MediaKit.ensureInitialized(
      libmpv: Platform.isLinux
          ? bundledLibmpv(
              Platform.resolvedExecutable,
              exists: (path) => File(path).existsSync(),
            )
          : null,
    );
    return true;
  } on Object {
    // No libmpv at all (`flutter run` on a bare system): Ka7 without player.
    return false;
  }
}

/// yt-dlp and ffmpeg, installed by the app when missing.
Future<Ka7App> _desktop(Ka7Store store, Directory support) async {
  final windows = Platform.isWindows;
  final home =
      Platform.environment[windows ? 'USERPROFILE' : 'HOME'] ?? support.path;
  // ~/Musique/Ka7 and ~/Vidéos/Ka7: Ka7's own folders, as on the phone.
  Future<String> folder(UserFolder kind) =>
      ka7Folder(kind, run: Process.run, home: home, windows: windows);
  Future<void> open(String target) =>
      openOnDesktop(target, run: Process.run, windows: windows);
  final binaries = EngineBinaries(
    folder: '${support.path}/bin',
    run: Process.run,
    fetch: httpFetch,
    windows: windows,
  );
  // Only the app's own yt-dlp: one from the PATH belongs to the system.
  final daily = _daily(
    store,
    binaries,
    (b) => b.updateYtDlp(),
    manages: (ytDlp) => ytDlp.startsWith(binaries.folder),
  );
  // Covers inside the music files, read out by the ffmpeg found (once found,
  // not looked for again at each cover).
  String? ffmpeg;
  final covers = EmbeddedCovers(
    ffmpeg: () async => ffmpeg ??= (await binaries.check()).ffmpeg,
    run: (executable, arguments) =>
        Process.run(executable, arguments, stdoutEncoding: null),
  );
  return Ka7App(
    thumbnail: _thumbnail,
    mediaBackend: _player ? MediaKitBackend.new : null,
    picture: NetworkImage.new,
    artwork: (file) => LoadedImage(file, covers.of),
    engineSetup: daily,
    // « Modifier les infos »: with the ffmpeg found when saving.
    tagWriter: EngineTagWriter(binaries, run: Process.run),
    pickImage: _pickImage,
    // Music tab: the folders chosen in Settings, tags read by the ffprobe
    // next to the ffmpeg found (none yet: files by their names).
    folderLibrary: (folders) => FolderLibrarySource(
      folders: folders.read,
      ka7Folders: folders.ka7,
      ffprobe: () async =>
          FfmpegTagWriter.of(await binaries.check(), run: Process.run)?.ffprobe,
      run: Process.run,
    ),
    // A failing title updates yt-dlp when today's update failed (KA-35).
    enginesFor: (status, settings) => (
      extractor: RefreshingExtractor(
        YtDlpExtractor(
          run: Process.run,
          executable: status!.ytDlp!,
          mixLimit: () => settings.mixLimit,
        ),
        refresh: daily.refreshAfterFailure,
      ),
      downloader: RefreshingDownloader(
        YtDlpDownloader(
          start: Process.start,
          executable: status.ytDlp!,
          ffmpegPath: status.ffmpeg,
        ),
        refresh: daily.refreshAfterFailure,
      ),
    ),
    store: store,
    defaultFolders: {
      MediaFormat.mp3: await folder(UserFolder.music),
      MediaFormat.mp4: await folder(UserFolder.videos),
    },
    pickFolder: FilePicker.getDirectoryPath,
    openFolder: open,
    pickMediaFolder: (from) async {
      final path = await FilePicker.getDirectoryPath(initialDirectory: from);
      return path == null
          ? null
          : (folder: path, label: folderLabel(path, home: home));
    },
    listMediaFolder: listFolderMedia,
    // M3U8 playlists: in a folder picked, the music folder first.
    playlistFiles: DesktopPlaylistFiles(
      chooseFolder: () async => FilePicker.getDirectoryPath(
        initialDirectory: File(await folder(UserFolder.music)).parent.path,
      ),
      chooseFile: _pickPlaylistFile,
    ),
    acceptDrops: true,
    appVersion: _appVersion,
    latestRelease: _latestRelease,
    distribution: _distribution,
    openUrl: open,
    pickLinksFile: _pickLinksFile,
    // Linux only (notify-send); Windows: nothing yet.
    notifier: windows ? null : DesktopNotifier(run: Process.run),
    // Original audio too (no re-encoding), as on Android.
    formats: const [MediaFormat.mp3, MediaFormat.m4a, MediaFormat.mp4],
    // Deleted by hand: no longer « already there ».
    fileExists: (path, _) => File(path).exists(),
  );
}

/// Android: yt-dlp, Python and ffmpeg embedded (youtubedl-android), then
/// youtube_explode as a fallback.
/// iOS: youtube_explode in Dart, original audio (m4a) and mp4, no ffmpeg yet.
Future<Ka7App> _mobile(Ka7Store store) async {
  // Android: the app's own external folder (then MediaStore), no permission.
  // iOS: Documents, shown in the Files app.
  final root = Platform.isAndroid
      ? (await getExternalStorageDirectory())!
      : await getApplicationDocumentsDirectory();
  final folders = {
    MediaFormat.mp3: '${root.path}/Music',
    MediaFormat.mp4: '${root.path}/Movies',
  };
  if (Platform.isAndroid) {
    final ytDlp = AndroidYtDlp();
    // Loaded by Ka7App, handed over with the engines, before any download.
    AppSettings? destinations;
    // youtube_explode takes over when yt-dlp breaks (m4a and mp4 only).
    final explode = ExplodeEngine(
      source: YoutubeExplodeSource(),
      mixLimit: () => destinations?.mixLimit ?? defaultMixLimit(),
    );
    final notifier = AndroidRunNotifier();
    final mediaStore = AndroidMediaStore();
    final library = AndroidLibrarySource();
    String folderOf(MediaFormat format) =>
        folders[format == MediaFormat.mp4 ? format : MediaFormat.mp3]!;
    final daily = _daily(
      store,
      AndroidEngineSetup(ytDlp),
      (s) => s.updateYtDlp(),
    );
    return Ka7App(
      thumbnail: _thumbnail,
      mediaBackend: MediaKitBackend.new,
      picture: NetworkImage.new,
      engineSetup: daily,
      enginesFor: (_, settings) {
        destinations = settings;
        return (
          extractor: FallbackExtractor([
            // A failing link updates yt-dlp when the launch update failed
            // (first launch offline: KA-35), before youtube_explode.
            RefreshingExtractor(
              YtDlpExtractor(run: ytDlp.run, mixLimit: () => settings.mixLimit),
              refresh: daily.refreshAfterFailure,
            ),
            explode,
          ]),
          // Then moved to Music/Ka7 or Movies/Ka7, seen by every player.
          downloader: PublishingDownloader(
            FallbackDownloader({
              'yt-dlp': RefreshingDownloader(
                YtDlpDownloader(start: ytDlp.start),
                refresh: daily.refreshAfterFailure,
              ),
              explode.name: explode,
            }),
            folders: folderOf,
            // Where the user chose, or Music/Ka7 and Movies/Ka7.
            publish: (path, relative, format) => mediaStore.publish(
              path,
              relative,
              format,
              tree: settings.destinationFor(format)?.uri,
            ),
          ),
        );
      },
      store: store,
      formats: const [MediaFormat.mp3, MediaFormat.m4a, MediaFormat.mp4],
      sharedLinks: sharedLinks(),
      background: AndroidBackgroundWork(),
      notifier: notifier,
      askNotifications: notifier.askPermission,
      appVersion: _appVersion,
      latestRelease: _latestRelease,
      distribution: _distribution,
      openUrl: openUrlOnAndroid,
      // Downloaded to the app's own folder, then moved by MediaStore.
      shownFolder: (format) =>
          format == MediaFormat.mp4 ? 'Movies/Ka7' : 'Music/Ka7',
      pickLinksFile: _pickLinksFile,
      // Deleted by hand from Music/Ka7: no longer « already there ».
      fileExists: mediaStore.existsFor(
        folderOf,
        stillLocal: (path) => File(path).exists(),
        tree: (format) => destinations?.destinationFor(format)?.uri,
      ),
      pickDestination: pickAndroidFolder,
      // Every song of the phone (Music tab), from MediaStore.
      librarySource: library,
      // Album covers, read by Android.
      artwork: (address) => LoadedImage(address, library.artwork),
      // « Modifier les infos »: any song, with the user's OK for others'.
      tagWriter: AndroidTagWriter(
        run: Process.run,
        nativeDir: androidNativeDir,
      ),
      pickImage: _pickImage,
      // Moved to Music/Ka7 (or the folder chosen) after downloading: played
      // from there, not from where it was made.
      locateFile: mediaStore.locateFor(
        folderOf,
        stillLocal: (path) => File(path).exists(),
        tree: (format) => destinations?.destinationFor(format)?.uri,
      ),
      // Music goes on with the screen off; controls in the notification
      // and on the lock screen.
      onPlayer: (player, l10n) => unawaited(_mediaSession(player, l10n)),
      // Any folder, SD card included, played as a list.
      // `from`: the destination chosen, if any (else the app's own folder,
      // useless here: Music/Ka7).
      pickMediaFolder: (from) async => switch (await pickAndroidFolder(
        from: from != null && from.startsWith('content://') ? from : null,
      )) {
        (:final uri, :final label) => (folder: uri, label: label),
        null => null,
      },
      listMediaFolder: listAndroidFolder,
      // M3U8 playlists, in Music/Playlists.
      playlistFiles: AndroidPlaylistFiles(chooseFile: _pickPlaylistFile),
      // Downloaded first to the app's own folder, no picker: MediaStore files them.
      defaultFolders: folders,
    );
  }
  AppSettings? current;
  final engine = ExplodeEngine(
    source: YoutubeExplodeSource(),
    mixLimit: () => current?.mixLimit ?? defaultMixLimit(),
  );
  return Ka7App(
    thumbnail: _thumbnail,
    mediaBackend: MediaKitBackend.new,
    picture: NetworkImage.new,
    enginesFor: (_, settings) {
      current = settings;
      return (extractor: engine, downloader: engine);
    },
    store: store,
    formats: const [MediaFormat.m4a, MediaFormat.mp4],
    defaultFolders: folders,
    pickLinksFile: _pickLinksFile,
    pickFolder: FilePicker.getDirectoryPath,
  );
}

/// Android's media session: a playback service (`mediaPlayback`, beside the
/// downloads' `dataSync`), the notification and lock screen controls.
Future<void> _mediaSession(
  PlayerController player,
  AppLocalizations l10n,
) async {
  // Pauses for a call or another app, quieter under a notification sound,
  // pauses when headphones are pulled out.
  AudioFocus(player, await AndroidFocusEvents.start());
  await AudioService.init(
    builder: () => PlayerSession(player, l10n: l10n, cover: _cover),
    config: AudioServiceConfig(
      androidNotificationChannelId: 'mg.rakoto.ka7.playback',
      androidNotificationChannelName: l10n.playerNotificationChannel,
      androidNotificationIcon: 'drawable/ic_notification',
      // Kept while paused: Android 12+ may refuse to start it again from
      // the lock screen.
      androidStopForegroundOnPause: false,
      fastForwardInterval: jump,
      rewindInterval: jump,
    ),
  );
}

/// YouTube's picture of the track (480×360), when it comes from YouTube;
/// none for a folder's own file. Kept by the system once fetched: shown
/// offline too, after a first time online.
Uri? _cover(Track track) =>
    RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(track.videoId)
    ? Uri.parse('https://i.ytimg.com/vi/${track.videoId}/hqdefault.jpg')
    : null;

/// When the app's own yt-dlp last updated itself (ISO 8601, UTC).
const _ytDlpUpdatedKey = 'ytdlp.updated';

/// Native picker on a `links.txt` (flow 1, import a file).
Future<String?> _pickLinksFile() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['txt'],
  );
  if (files.isEmpty) return null;
  return utf8.decode(await files.first.readAsBytes(), allowMalformed: true);
}

/// An `.m3u8` or `.m3u` playlist to import: its path, or null. Any file
/// where the system cannot filter by these extensions.
Future<String?> _pickPlaylistFile() async {
  List<PlatformFile> files;
  try {
    files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['m3u8', 'm3u'],
    );
  } on Object {
    files = await FilePicker.pickFiles();
  }
  return files.isEmpty ? null : files.first.path;
}

/// A picture for a cover (« Changer la pochette »): its path, or null.
Future<String?> _pickImage() async {
  final files = await FilePicker.pickFiles(type: FileType.image);
  return files.isEmpty ? null : files.first.path;
}

/// [setup], with yt-dlp updated at most once a day when the tools are
/// checked (desktop: the app's own copy; Android: the embedded one).
DailyUpdate _daily<S extends EngineSetup>(
  Ka7Store store,
  S setup,
  Future<bool> Function(S setup) update, {
  bool Function(String ytDlp)? manages,
}) => DailyUpdate(
  setup,
  manages: manages,
  update: () => update(setup),
  lastUpdate: () async =>
      DateTime.tryParse(await store.setting(_ytDlpUpdatedKey) ?? ''),
  saveUpdate: (at) =>
      store.setSetting(_ytDlpUpdatedKey, at.toUtc().toIso8601String()),
  now: DateTime.now,
);
