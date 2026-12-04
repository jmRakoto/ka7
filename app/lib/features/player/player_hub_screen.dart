import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_store/ka7_store.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/ka7_logo.dart';
import '../../widgets/ka7_page.dart';
import '../../widgets/reorder_hint.dart';
import '../../widgets/video_thumbnail.dart';
import '../music/album_cover.dart';
import '../music/album_screen.dart';
import '../music/artist_screen.dart';
import '../music/auto_lists.dart';
import '../music/edit_tags_screen.dart';
import '../music/song.dart';
import '../music/song_tile.dart';
import '../playlists/add_to_playlist.dart';
import '../playlists/m3u_actions.dart';
import '../playlists/playlist_m3u.dart';
import '../playlists/playlist_screen.dart';
import '../preview/durations.dart';
import 'player_controller.dart';
import 'player_texts.dart';
import 'track.dart';

/// The offline player: what plays, every downloaded file, the playlists.
class PlayerHubScreen extends StatefulWidget {
  const PlayerHubScreen({
    super.key,
    required this.store,
    required this.player,
    required this.changes,
    required this.onOpenPlayer,
    this.thumbnail,
    this.pickFolder,
    this.listFolder,
    this.library,
    this.artwork,
    this.stats,
    this.now = DateTime.now,
    this.tagWriter,
    this.pickImage,
    this.shown,
    this.playlistFiles,
  });

  /// Writes and reads M3U8 playlists; null: no export nor import.
  final PlaylistFiles? playlistFiles;

  /// Writes the tags of a song (« Modifier les infos »); null: not offered.
  /// Whether Musique is on screen. The first time it is, with no access
  /// to the music yet, the system question shows, once ever; null: never
  /// asked by itself.
  final ValueListenable<bool>? shown;

  final TagWriter? tagWriter;

  /// Picks a picture for a cover (gallery or file); null: not offered.
  final Future<String?> Function()? pickImage;

  /// What was listened to, for the automatic lists; null: none shown.
  final PlayStats? stats;
  final DateTime Function() now;

  /// The device's music (index at once, then each new read); null where
  /// there is none to read: the files downloaded with Ka7 then.
  final LibraryRepository? library;

  /// A cover of the device's music, by its path or address; none when null.
  final ImageProvider Function(String artwork)? artwork;

  /// Picks a folder to play as a list; null where none can be picked.
  final Future<({String folder, String label})?> Function()? pickFolder;

  /// The playable files of a folder list, read each time it opens.
  final Future<List<MediaFile>> Function(String folder)? listFolder;

  final Ka7Store store;
  final PlayerController player;

  /// Ticks whenever the history changes.
  final Listenable changes;
  final VoidCallback onOpenPlayer;
  final ImageProvider Function(String videoId)? thumbnail;

  @override
  State<PlayerHubScreen> createState() => _PlayerHubScreenState();
}

/// The four views of the Musique tab.
enum MusicView { titles, artists, albums, lists }

/// What Titres shows: everything, music only, or videos only.
enum _Kind { all, audio, video }

class _PlayerHubScreenState extends State<PlayerHubScreen>
    with WidgetsBindingObserver {
  /// The device's music: whether Ka7 may read it; null without a library.
  LibraryAccess? _access;

  var _view = MusicView.titles;
  var _kind = _Kind.all;

  /// How many songs each automatic list holds now; empty without stats.
  var _autoCounts = <AutoList, int>{};

  /// What is searched in each view, kept when switching views.
  final _searches = {
    for (final view in MusicView.values) view: TextEditingController(),
  };

  String _query(MusicView view) => _searches[view]!.text.trim();

  /// The search field of [view].
  Widget _searchField(MusicView view, String hint) => TextField(
    key: ValueKey(
      view == MusicView.titles ? 'player-search' : ('music-search', view),
    ),
    controller: _searches[view],
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search),
      hintText: hint,
    ),
    onChanged: (_) => setState(() {}),
  );

  /// Says nothing matches the search, under its field.
  Widget _noMatch(String text) => Padding(
    key: ValueKey(('no-match', text)),
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Text(text),
  );
  late Future<(List<Song>, List<UserPlaylist>)> _loaded = _load();

  /// Each new read of the device's music shows at once.
  StreamSubscription<List<LibraryTrack>>? _read;

  /// The device's music by title, with the videos downloaded with Ka7
  /// (the music library holds none); without it (none here, or access
  /// refused), the files downloaded with Ka7.
  Future<(List<Song>, List<UserPlaylist>)> _load() async {
    final library = widget.library;
    final access = await library?.source.access();
    _access = access;
    final List<Song> songs;
    if (library != null && access != LibraryAccess.denied) {
      final tracks = library.tracks ?? const <LibraryTrack>[];
      final there = {for (final track in tracks) track.location};
      final videos = [
        for (final song in await _downloaded())
          if (song.track.video && !there.contains(song.info.location)) song,
      ];
      final songOf = {
        for (final track in tracks) track: Song.ofLibrary(track),
        for (final video in videos) video.info: video,
      };
      songs = songsOf(tracksSorted(songOf.keys), songOf);
    } else {
      songs = await _downloaded();
    }
    if (widget.stats case final stats?) {
      _autoCounts = {
        for (final list in AutoList.values)
          list: (await _autoList(list, stats, songs)).length,
      };
    }
    return (songs, await widget.store.playlists());
  }

  Future<List<AutoEntry>> _autoList(
    AutoList list,
    PlayStats stats,
    List<Song> songs,
  ) => autoListOf(list, stats: stats, songs: songs, now: widget.now());

  /// Worked out again as it opens; the counts too, once back.
  Future<void> _openAuto(AutoList list, List<Song> songs) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AutoListScreen(
          list: list,
          load: () => _autoList(list, widget.stats!, songs),
          player: widget.player,
          thumbnail: widget.thumbnail,
          artwork: widget.artwork,
        ),
      ),
    );
    if (mounted) _reload();
  }

  /// Written: the library and the player show it at once.
  Future<void> _edit(Song song) async {
    final written = await Navigator.of(context).push<LibraryTrack>(
      MaterialPageRoute(
        builder: (_) => EditTagsScreen(
          track: song.info,
          writer: widget.tagWriter!,
          pickImage: widget.pickImage,
          artwork: widget.artwork,
        ),
      ),
    );
    if (written == null) return;
    // Its cover may have changed: read again, not the one kept.
    for (final cover in {song.info.artwork, written.artwork}.nonNulls) {
      await widget.artwork?.call(cover).evict();
    }
    widget.player.updateTrack(Track.ofLibrary(written));
    await widget.library?.put(written);
  }

  /// Downloaded files, newest first, each title and format once: the latest.
  Future<List<Song>> _downloaded() async {
    final seen = <(String, MediaFormat)>{};
    return [
      for (final item in await widget.store.history())
        if (item.status == HistoryStatus.succeeded &&
            item.path != null &&
            seen.add((item.videoId, item.format)))
          Song.ofHistory(item),
    ];
  }

  void _reload() {
    final loaded = _load();
    setState(() {
      _loaded = loaded;
    });
  }

  @override
  void initState() {
    super.initState();
    widget.changes.addListener(_reload);
    WidgetsBinding.instance.addObserver(this);
    _read = widget.library?.changes.listen((_) => _reload());
    widget.shown?.addListener(_firstShown);
    if (widget.shown?.value ?? false) unawaited(_firstShown());
  }

  static const _askedKey = 'music.accessAsked';

  /// Musique on screen for the first time, no access yet: the system
  /// question, once ever (a refusal is not asked again, the card stays).
  Future<void> _firstShown() async {
    final shown = widget.shown!;
    if (!shown.value) return;
    shown.removeListener(_firstShown);
    final library = widget.library;
    if (library == null) return;
    if (await widget.store.setting(_askedKey) != null) return;
    if (await library.source.access() != LibraryAccess.denied) return;
    await widget.store.setSetting(_askedKey, '1');
    if (mounted) await _askAccess();
  }

  @override
  void dispose() {
    widget.changes.removeListener(_reload);
    widget.shown?.removeListener(_firstShown);
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_read?.cancel());
    for (final search in _searches.values) {
      search.dispose();
    }
    super.dispose();
  }

  /// Back from the system settings: access may have been given there.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _access != LibraryAccess.denied) {
      return;
    }
    unawaited(_afterAccess(widget.library!.source.access()));
  }

  Future<void> _askAccess() =>
      _afterAccess(widget.library!.source.requestAccess());

  /// Given: the music read again and shown; refused: as it was.
  Future<void> _afterAccess(Future<LibraryAccess> asked) async {
    if (await asked == LibraryAccess.denied || !mounted) return;
    await widget.library!.refresh();
    if (mounted) _reload();
  }

  void _play(List<Song> songs, {int start = 0, bool shuffle = false}) =>
      unawaited(
        playSongs(widget.player, songs, start: start, shuffle: shuffle),
      );

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  void _openArtist(ArtistGroup artist, Map<LibraryTrack, Song> songOf) => _push(
    ArtistScreen(
      artist: artist,
      songs: songsOf(artist.tracks, songOf),
      songOf: songOf,
      player: widget.player,
      artwork: widget.artwork,
      onAddToPlaylist: _addToPlaylist,
    ),
  );

  void _openAlbum(AlbumGroup album, Map<LibraryTrack, Song> songOf) => _push(
    AlbumScreen(
      album: album,
      songs: songsOf(album.tracks, songOf),
      player: widget.player,
      artwork: widget.artwork,
      onAddToPlaylist: _addToPlaylist,
    ),
  );

  /// Every list, in their order, each with its tracks in theirs; a folder
  /// list as its folder holds it now.
  Future<void> _playLists(
    List<UserPlaylist> playlists, {
    bool shuffle = false,
  }) async {
    final tracks = <Track>[];
    for (final playlist in playlists) {
      if (playlist.folder case final folder?) {
        final files = await widget.listFolder?.call(folder) ?? const [];
        tracks.addAll([for (final file in files) Track.ofFile(file)]);
      } else {
        tracks.addAll([
          for (final track in await widget.store.playlistTracks(playlist.id))
            Track.ofPlaylist(track),
        ]);
      }
    }
    if (tracks.isEmpty) return;
    final player = widget.player..setShuffle(false);
    await player.playAll(tracks);
    if (shuffle) player.setShuffle(true);
  }

  /// On screen at once, then in the store.
  Future<void> _orderLists(List<UserPlaylist> playlists, int from, int to) {
    final moved = [...playlists];
    moved.insert(to, moved.removeAt(from));
    final loaded = _loaded;
    setState(() {
      _loaded = loaded.then((value) => (value.$1, moved));
    });
    return widget.store.orderPlaylists([for (final p in moved) p.id]);
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final name = await askPlaylistName(
      context,
      title: l10n.newPlaylist,
      action: l10n.createButton,
    );
    if (name == null) return;
    await widget.store.createPlaylist(name);
    if (mounted) _reload();
  }

  Future<void> _addFolder() async {
    final picked = await widget.pickFolder!();
    if (picked == null) return;
    final label = picked.label;
    final name = label.split('/').where((part) => part.isNotEmpty).lastOrNull;
    await widget.store.createFolderPlaylist(
      name ?? label,
      folder: picked.folder,
      label: label,
    );
    if (mounted) _reload();
  }

  Future<void> _open(UserPlaylist playlist) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaylistScreen(
          store: widget.store,
          player: widget.player,
          playlist: playlist,
          listFolder: widget.listFolder,
          pickFolder: widget.pickFolder,
          // Everything in Musique, as Titres shows it.
          music: _music,
          files: widget.playlistFiles,
          artwork: widget.artwork,
        ),
      ),
    );
    if (mounted) _reload();
  }

  /// Everything in Musique, as Titres shows it.
  Future<List<PickableTrack>> _music() async => [
    for (final song in (await _loaded).$1) song.pickable,
  ];

  Future<void> _exportAll(List<UserPlaylist> playlists) async {
    final music = await _music();
    if (!mounted) return;
    await exportPlaylists(
      context,
      playlists: playlists,
      store: widget.store,
      files: widget.playlistFiles!,
      listFolder: widget.listFolder,
      locate: widget.player.locate,
      music: music,
    );
  }

  Future<void> _import() async {
    final music = await _music();
    if (!mounted) return;
    final made = await importM3u(
      context,
      store: widget.store,
      files: widget.playlistFiles!,
      music: music,
      locate: widget.player.locate,
    );
    if (made && mounted) _reload();
  }

  Future<void> _addToPlaylist(List<Song> songs) async {
    await addToPlaylist(context, widget.store, [
      for (final song in songs) song.playlistTrack,
    ]);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: _loaded,
      builder: (context, snapshot) {
        final (files, playlists) =
            snapshot.data ?? (const <Song>[], const <UserPlaylist>[]);
        final infos = [for (final song in files) song.info];
        // Albums and artists are music: a downloaded video is in neither.
        final music = [
          for (final song in files)
            if (song.history == null || !song.track.video) song.info,
        ];
        final songOf = {for (final song in files) song.info: song};
        final found = searchTracks(infos, _query(MusicView.titles)).toSet();
        final videos = files.where((song) => song.track.video).length;
        // No videos: nothing to choose, everything shown.
        final kind = videos == 0 ? _Kind.all : _kind;
        final shown = [
          for (final song in files)
            if (found.contains(song.info) &&
                switch (kind) {
                  _Kind.all => true,
                  _Kind.audio => !song.track.video,
                  _Kind.video => song.track.video,
                })
              song,
        ];
        final artists = artistsOf(music);
        final albums = albumsOf(music);
        final foundArtists = searchArtists(artists, _query(MusicView.artists));
        final foundAlbums = searchAlbums(albums, _query(MusicView.albums));
        final phone = MediaQuery.sizeOf(context).width < compactWidth;
        // The device's music read, and none there.
        final empty = _access == null || _access == LibraryAccess.denied
            ? l10n.playerEmpty
            : l10n.musicNoneFound;
        return Scaffold(
          body: Ka7Page(
            title: l10n.navMusic,
            children: [
              _NowPlaying(
                player: widget.player,
                onOpen: widget.onOpenPlayer,
                thumbnail: widget.thumbnail,
              ),
              _ViewPicker(
                view: _view,
                titles: files.length,
                artists: artists.length,
                albums: albums.length,
                lists: playlists.length,
                onChanged: (view) => setState(() => _view = view),
              ),
              const SizedBox(height: 16),
              if (_access == LibraryAccess.denied &&
                  _view != MusicView.lists) ...[
                _NoAccess(onAllow: _askAccess),
                const SizedBox(height: 16),
              ],
              if (!snapshot.hasData)
                const SizedBox.shrink()
              else if (_view == MusicView.artists)
                if (artists.isEmpty)
                  EmptyState(empty)
                else ...[
                  _searchField(MusicView.artists, l10n.musicSearchArtists),
                  const SizedBox(height: 12),
                  if (foundArtists.isEmpty) _noMatch(l10n.musicNoArtistMatch),
                  for (final artist in foundArtists)
                    _ArtistTile(
                      key: ValueKey(('artist', artist.name)),
                      artist: artist,
                      onOpen: () => _openArtist(artist, songOf),
                    ),
                ]
              else if (_view == MusicView.albums)
                if (albums.isEmpty)
                  EmptyState(empty)
                else ...[
                  _searchField(MusicView.albums, l10n.musicSearchAlbums),
                  const SizedBox(height: 12),
                  if (foundAlbums.isEmpty) _noMatch(l10n.musicNoAlbumMatch),
                  ...albumRows(
                    foundAlbums,
                    columns: phone ? 2 : 4,
                    artwork: widget.artwork,
                    onOpen: (album) => _openAlbum(album, songOf),
                  ),
                ]
              else if (_view == MusicView.lists) ...[
                if (widget.stats != null) ...[
                  for (final list in AutoList.values)
                    Card(
                      key: ValueKey(('auto-list', list)),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Icon(list.icon),
                        title: Text(list.name(l10n)),
                        subtitle: Text(l10n.trackCount(_autoCounts[list] ?? 0)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openAuto(list, files),
                      ),
                    ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _create,
                      icon: const Icon(Icons.add),
                      label: Text(l10n.newPlaylist),
                    ),
                    if (widget.pickFolder != null)
                      OutlinedButton.icon(
                        onPressed: _addFolder,
                        icon: const Icon(Icons.create_new_folder_outlined),
                        label: Text(l10n.addFolder),
                      ),
                    if (widget.playlistFiles != null) ...[
                      OutlinedButton.icon(
                        onPressed: _import,
                        icon: const Icon(Icons.file_open_outlined),
                        label: Text(l10n.importPlaylist),
                      ),
                      if (playlists.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => _exportAll(playlists),
                          icon: const Icon(Icons.save_alt),
                          label: Text(l10n.exportAll),
                        ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                if (playlists.isEmpty)
                  EmptyState(l10n.playlistsEmpty)
                else ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _playLists(playlists),
                        icon: const Icon(Icons.play_arrow),
                        label: Text(l10n.playAll),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _playLists(playlists, shuffle: true),
                        icon: const Icon(Icons.shuffle),
                        label: Text(l10n.shuffleAll),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (playlists.length > 1) ReorderHint(l10n.reorderListsHint),
                  // Few lists: built at once, the page scrolls them.
                  ReorderableListView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    onReorderItem: (from, to) =>
                        _orderLists(playlists, from, to),
                    children: [
                      // A long press anywhere on a list moves it too.
                      for (final (i, playlist) in playlists.indexed)
                        ReorderableDelayedDragStartListener(
                          key: ValueKey(('playlist', playlist.id)),
                          index: i,
                          child: Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: ReorderableDragStartListener(
                                index: i,
                                child: const Icon(Icons.drag_handle),
                              ),
                              title: Row(
                                children: [
                                  Icon(
                                    playlist.isFolder
                                        ? Icons.folder_outlined
                                        : Icons.queue_music,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(playlist.name)),
                                ],
                              ),
                              subtitle: Text(
                                playlist.folderLabel ??
                                    l10n.trackCount(playlist.trackCount),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _open(playlist),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ] else if (files.isEmpty)
                EmptyState(empty)
              else ...[
                _searchField(MusicView.titles, l10n.playerSearch),
                if (videos > 0) ...[
                  const SizedBox(height: 12),
                  _KindPicker(
                    key: const ValueKey('music-kind'),
                    kind: kind,
                    all: files.length,
                    videos: videos,
                    onChanged: (kind) => setState(() => _kind = kind),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: shown.isEmpty ? null : () => _play(shown),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.playAll),
                    ),
                    OutlinedButton.icon(
                      onPressed: shown.isEmpty
                          ? null
                          : () => _play(shown, shuffle: true),
                      icon: const Icon(Icons.shuffle),
                      label: Text(l10n.shuffleAll),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (shown.isEmpty) _noMatch(l10n.playerNoMatch),
                for (final (i, song) in shown.indexed)
                  SongTile(
                    key: ValueKey(('song', song.info.id, song.info.format)),
                    song: song,
                    thumbnail: widget.thumbnail,
                    artwork: widget.artwork,
                    onPlay: () => _play(shown, start: i),
                    onPlayNext: () => widget.player.playNext(song.track),
                    onEnqueue: () => widget.player.enqueue(song.track),
                    onAddToPlaylist: () => _addToPlaylist([song]),
                    // Songs of the device's music, in a format Ka7 writes.
                    onEdit:
                        widget.tagWriter != null &&
                            song.history == null &&
                            canEditTags(song.info)
                        ? () => _edit(song)
                        : null,
                    onOpenAlbum: switch (albums
                        .where(
                          (a) => !a.hasNoName && a.tracks.contains(song.info),
                        )
                        .firstOrNull) {
                      final album? when song.history == null =>
                        () => _openAlbum(album, songOf),
                      _ => null,
                    },
                    onOpenArtist: switch (artists
                        .where(
                          (a) => !a.isUnknown && a.tracks.contains(song.info),
                        )
                        .firstOrNull) {
                      final artist? when song.history == null =>
                        () => _openArtist(artist, songOf),
                      _ => null,
                    },
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Titres · Artistes · Albums · Listes: text only on a phone, across the
/// whole width; an icon beside each label on a wider screen.
class _ViewPicker extends StatelessWidget {
  const _ViewPicker({
    required this.view,
    required this.titles,
    required this.artists,
    required this.albums,
    required this.lists,
    required this.onChanged,
  });

  final MusicView view;
  final int titles;
  final int artists;
  final int albums;
  final int lists;
  final ValueChanged<MusicView> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final phone = MediaQuery.sizeOf(context).width < compactWidth;
    ButtonSegment<MusicView> segment(
      MusicView value,
      IconData icon,
      String label,
    ) => ButtonSegment(
      value: value,
      icon: phone ? null : Icon(icon),
      // A long count shrinks instead of overflowing a narrow phone.
      label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
    );
    final picker = SegmentedButton<MusicView>(
      showSelectedIcon: false,
      expandedInsets: phone ? EdgeInsets.zero : null,
      style: phone
          ? const ButtonStyle(
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 4),
              ),
            )
          : null,
      segments: [
        segment(
          MusicView.titles,
          Icons.music_note_outlined,
          l10n.playerTitles(titles),
        ),
        segment(
          MusicView.artists,
          Icons.person_outline,
          l10n.musicArtistsCount(artists),
        ),
        segment(
          MusicView.albums,
          Icons.album_outlined,
          l10n.musicAlbumsCount(albums),
        ),
        segment(MusicView.lists, Icons.queue_music, l10n.playerLists(lists)),
      ],
      selected: {view},
      onSelectionChanged: (choice) => onChanged(choice.single),
    );
    return phone
        ? picker
        : Align(alignment: Alignment.centerLeft, child: picker);
  }
}

/// Tout · Audio · Vidéo, each with its count, above the titles.
class _KindPicker extends StatelessWidget {
  const _KindPicker({
    super.key,
    required this.kind,
    required this.all,
    required this.videos,
    required this.onChanged,
  });

  final _Kind kind;
  final int all;
  final int videos;
  final ValueChanged<_Kind> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (value, label) in [
            (_Kind.all, l10n.filterAll(all)),
            (_Kind.audio, l10n.filterAudio(all - videos)),
            (_Kind.video, l10n.filterVideo(videos)),
          ])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(label),
                selected: kind == value,
                showCheckmark: false,
                onSelected: (_) => onChanged(value),
              ),
            ),
        ],
      ),
    );
  }
}

/// What plays now, at the top; a tap opens the whole player.
class _NowPlaying extends StatelessWidget {
  const _NowPlaying({
    required this.player,
    required this.onOpen,
    required this.thumbnail,
  });

  final PlayerController player;
  final VoidCallback onOpen;
  final ImageProvider Function(String videoId)? thumbnail;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final track = player.current;
      if (track == null) return const SizedBox.shrink();
      final l10n = AppLocalizations.of(context);
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final total = player.duration.inMilliseconds;
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Card(
          color: scheme.primaryContainer,
          margin: EdgeInsets.zero,
          // Says what a tap does: the picture shows it, the name tells it.
          child: Semantics(
            button: true,
            label: '${l10n.playerOpen}, ${track.title}',
            child: Tooltip(
              message: l10n.playerOpen,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                  child: Row(
                    children: [
                      _Picture(player: player, thumbnail: thumbnail),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.playerNowPlaying,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 6),
                            LinearProgressIndicator(
                              backgroundColor: scheme.onPrimaryContainer
                                  .withValues(alpha: 0.18),
                              value: total == 0
                                  ? 0
                                  : player.position.inMilliseconds / total,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              statusText(l10n, player) ??
                                  '${clock(player.position)} / ${clock(player.duration)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onPrimaryContainer,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Their own taps: they do not open the player.
                      IconButton(
                        tooltip: l10n.playerPrevious,
                        // DESIGN.md: 48 px touch targets.
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: player.previous,
                        color: scheme.onPrimaryContainer,
                        icon: const Icon(Icons.skip_previous),
                      ),
                      PlayPauseButton(player: player, big: true),
                      IconButton(
                        tooltip: l10n.playerNext,
                        // DESIGN.md: 48 px touch targets.
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: player.next,
                        color: scheme.onPrimaryContainer,
                        icon: const Icon(Icons.skip_next),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// What plays, as a picture that asks to be touched: a video's thumbnail,
/// or for a song the cassette of the player page; an « open » sign on it.
class _Picture extends StatelessWidget {
  const _Picture({required this.player, required this.thumbnail});

  final PlayerController player;
  final ImageProvider Function(String videoId)? thumbnail;

  /// Smaller on a phone: « En cours de lecture » keeps one line beside it.
  static double _widthFor(BuildContext context) =>
      MediaQuery.sizeOf(context).width < compactWidth ? 40 : 64;

  /// YouTube's ids only: a folder's own file has no picture to ask for.
  static final _youTubeId = RegExp(r'^[A-Za-z0-9_-]{11}$');

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final track = player.current!;
    final width = _widthFor(context);
    final picture = switch ((track.video, thumbnail)) {
      (true, final thumbnail?) when _youTubeId.hasMatch(track.videoId) =>
        VideoThumbnail(image: thumbnail(track.videoId), width: width),
      (true, _) => Container(
        width: width,
        height: width * 9 / 16,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(Icons.movie_outlined, color: scheme.onSurfaceVariant),
      ),
      // One turn every 4 seconds, as on the player page: still on pause.
      (false, _) => Ka7Logo(
        width: width,
        reelTurns: player.position.inMilliseconds / 4000,
      ),
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        picture,
        // Readable on any picture: accent disc, light icon.
        Positioned(
          right: -4,
          bottom: -4,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: scheme.primary,
              shape: BoxShape.circle,
              border: Border.all(color: scheme.primaryContainer, width: 2),
            ),
            child: Icon(Icons.open_in_full, size: 12, color: scheme.onPrimary),
          ),
        ),
      ],
    );
  }
}

/// One downloaded file: tap to play, the rest in a menu.

/// An artist: initial, name, its albums and tracks; a tap opens it.
class _ArtistTile extends StatelessWidget {
  const _ArtistTile({super.key, required this.artist, required this.onOpen});

  final ArtistGroup artist;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = artist.name ?? l10n.unknownArtist;
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(4, 2, 0, 2),
      leading: CircleAvatar(
        child: artist.isUnknown
            ? const Icon(Icons.person_outline)
            : Text(name.characters.first.toUpperCase()),
      ),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(l10n.artistCounts(artist.albumCount, artist.trackCount)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onOpen,
    );
  }
}

/// Ka7 may not read the device's music: says so, and asks.
class _NoAccess extends StatelessWidget {
  const _NoAccess({required this.onAllow});

  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lock_outline, color: scheme.onSecondaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.noMusicAccessTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.noMusicAccessBody,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onAllow,
              icon: const Icon(Icons.library_music_outlined),
              label: Text(l10n.allowMusicAccess),
            ),
          ],
        ),
      ),
    );
  }
}
