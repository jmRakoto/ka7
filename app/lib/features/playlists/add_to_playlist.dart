import 'package:flutter/material.dart';
import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_store/ka7_store.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/ka7_page.dart' show compactWidth;
import '../music/song.dart';

export '../music/song.dart' show PickableTrack;

/// Picks one of the user's playlists, or makes a new one, and adds
/// [tracks] at its end, in their order.
Future<void> addToPlaylist(
  BuildContext context,
  Ka7Store store,
  List<PlaylistTrack> tracks,
) async {
  final l10n = AppLocalizations.of(context);
  // A folder list follows its folder: nothing to add by hand.
  final playlists = [
    for (final playlist in await store.playlists())
      if (!playlist.isFolder) playlist,
  ];
  if (!context.mounted) return;
  final chosen = await showDialog<Object>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(l10n.addToPlaylist),
      children: [
        for (final playlist in playlists)
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(playlist),
            child: ListTile(
              leading: const Icon(Icons.queue_music),
              title: Text(playlist.name),
              subtitle: Text(l10n.trackCount(playlist.trackCount)),
            ),
          ),
        SimpleDialogOption(
          onPressed: () => Navigator.of(context).pop(_newPlaylist),
          child: ListTile(
            leading: const Icon(Icons.add),
            title: Text(l10n.newPlaylist),
          ),
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  final (int, String)? target = switch (chosen) {
    final UserPlaylist playlist => (playlist.id, playlist.name),
    _newPlaylist => await _create(context, store),
    _ => null,
  };
  if (target == null) return;
  final (id, name) = target;
  await store.addAllToPlaylist(id, tracks);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l10n.addedToPlaylist(name))));
}

/// Downloaded files, newest first, each title and format once.
Future<List<PickableTrack>> libraryTracks(Ka7Store store) async {
  final seen = <(String, MediaFormat)>{};
  return [
    for (final item in await store.history())
      if (item.status == HistoryStatus.succeeded &&
          item.path != null &&
          seen.add((item.videoId, item.format)))
        (
          track: PlaylistTrack.of(item),
          artist: null,
          album: item.album,
          cover: null,
        ),
  ];
}

/// A file of a folder, as a playlist keeps it: no YouTube id, its address
/// stands for one.
PlaylistTrack trackOfFile(MediaFile file) {
  final extension = file.name.split('.').last.toLowerCase();
  return PlaylistTrack(
    videoId: file.path,
    title: file.title,
    format: file.isVideo
        ? MediaFormat.mp4
        : extension == 'm4a'
        ? MediaFormat.m4a
        : MediaFormat.mp3,
    path: file.path,
  );
}

/// Lets the user tick tracks to add to the list [name], from the Musique
/// tab's [library] or from a folder they pick; null when cancelled. Tracks
/// whose path is in [present] are left out. The whole screen on a phone.
Future<List<PlaylistTrack>?> pickTracks(
  BuildContext context, {
  required String name,
  required List<PickableTrack> library,
  Set<String> present = const {},
  Future<({String folder, String label})?> Function()? pickFolder,
  Future<List<MediaFile>> Function(String folder)? listFolder,
  ImageProvider Function(String artwork)? artwork,
}) {
  final phone = MediaQuery.sizeOf(context).width < compactWidth;
  final picker = _TrackPicker(
    key: const ValueKey('track-picker'),
    name: name,
    phone: phone,
    library: [
      for (final pickable in library)
        if (!present.contains(pickable.track.path)) pickable,
    ],
    present: present,
    pickFolder: listFolder == null ? null : pickFolder,
    listFolder: listFolder,
    artwork: artwork,
  );
  return showDialog<List<PlaylistTrack>>(
    context: context,
    builder: (context) => phone
        ? Dialog.fullscreen(child: picker)
        : Dialog(
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 600,
                maxHeight: (MediaQuery.sizeOf(context).height - 80).clamp(
                  320,
                  760,
                ),
              ),
              child: picker,
            ),
          ),
  );
}

enum _Source { library, folder }

/// Everything, music only, or videos only.
enum _Kind { all, audio, video }

class _TrackPicker extends StatefulWidget {
  const _TrackPicker({
    super.key,
    required this.name,
    required this.phone,
    required this.library,
    required this.present,
    required this.pickFolder,
    required this.listFolder,
    required this.artwork,
  });

  final String name;
  final bool phone;
  final List<PickableTrack> library;
  final Set<String> present;
  final Future<({String folder, String label})?> Function()? pickFolder;
  final Future<List<MediaFile>> Function(String folder)? listFolder;
  final ImageProvider Function(String artwork)? artwork;

  @override
  State<_TrackPicker> createState() => _TrackPickerState();
}

class _TrackPickerState extends State<_TrackPicker> {
  var _source = _Source.library;
  var _search = '';
  var _kind = _Kind.all;

  /// Whatever the source or the search; added in the order shown.
  final _ticked = <PlaylistTrack>{};

  String? _folderLabel;
  List<PickableTrack> _folderTracks = const [];

  Future<void> _chooseFolder() async {
    final picked = await widget.pickFolder!();
    if (picked == null) return;
    final files = await widget.listFolder!(picked.folder);
    if (!mounted) return;
    setState(() {
      _folderLabel = picked.label;
      _folderTracks = [
        for (final file in files)
          if (!widget.present.contains(file.path))
            (track: trackOfFile(file), artist: null, album: null, cover: null),
      ];
    });
  }

  void _add() => Navigator.of(context).pop([
    for (final pickable in [...widget.library, ..._folderTracks])
      if (_ticked.contains(pickable.track)) pickable.track,
  ]);

  static bool _isVideo(PickableTrack pickable) =>
      pickable.track.format == MediaFormat.mp4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final from = switch (_source) {
      _Source.library => widget.library,
      _Source.folder => _folderTracks,
    };
    final videos = from.where(_isVideo).length;
    // No videos: nothing to choose, everything shown.
    final kind = videos == 0 ? _Kind.all : _kind;
    final shown = [
      for (final pickable in from)
        if (holdsWords(
              '${pickable.track.title} ${pickable.artist ?? ''} '
              '${pickable.album ?? ''}',
              _search,
            ) &&
            switch (kind) {
              _Kind.all => true,
              _Kind.audio => !_isVideo(pickable),
              _Kind.video => _isVideo(pickable),
            })
          pickable,
    ];
    final tickedShown = shown.where((p) => _ticked.contains(p.track)).length;
    final add = _ticked.isEmpty ? null : _add;
    final addLabel = Text(l10n.addTracksButton(_ticked.length));

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.pickFolder != null) ...[
                SegmentedButton<_Source>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: _Source.library,
                      icon: const Icon(Icons.library_music_outlined),
                      label: Text(l10n.addTracksLibrary),
                    ),
                    ButtonSegment(
                      value: _Source.folder,
                      icon: const Icon(Icons.folder_outlined),
                      label: Text(l10n.addTracksFolder),
                    ),
                  ],
                  selected: {_source},
                  onSelectionChanged: (value) =>
                      setState(() => _source = value.single),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                onChanged: (text) => setState(() => _search = text),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.searchMusic,
                ),
              ),
              if (videos > 0) ...[
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (value, label) in [
                        (_Kind.all, l10n.filterAll(from.length)),
                        (_Kind.audio, l10n.filterAudio(from.length - videos)),
                        (_Kind.video, l10n.filterVideo(videos)),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(label),
                            selected: kind == value,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _kind = value),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (_source == _Source.folder) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _chooseFolder,
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(_folderLabel ?? l10n.addTracksChooseFolder),
                ),
              ],
            ],
          ),
        ),
        if (shown.isNotEmpty)
          _SelectAll(
            shown: shown.length,
            tickedShown: tickedShown,
            ticked: _ticked.length,
            onChanged: (all) => setState(() {
              for (final pickable in shown) {
                all
                    ? _ticked.add(pickable.track)
                    : _ticked.remove(pickable.track);
              }
            }),
          ),
        const Divider(height: 1),
        Expanded(
          child: shown.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(switch ((_source, _search.isEmpty)) {
                      (_Source.folder, _) when _folderLabel == null => '',
                      (_, false) => l10n.playerNoMatch,
                      _ => l10n.addTracksNone,
                    }, textAlign: TextAlign.center),
                  ),
                )
              // Thousands of songs: only those on screen are built.
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: shown.length,
                  itemBuilder: (context, i) {
                    final pickable = shown[i];
                    final track = pickable.track;
                    return _PickRow(
                      key: ValueKey(('pick', track.path)),
                      pickable: pickable,
                      ticked: _ticked.contains(track),
                      artwork: widget.artwork,
                      onChanged: (on) => setState(
                        () => on ? _ticked.add(track) : _ticked.remove(track),
                      ),
                    );
                  },
                ),
        ),
      ],
    );

    final title = l10n.addTracksTo(widget.name);
    if (widget.phone) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: l10n.close,
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          // Two lines: the list's name is never cut by the button.
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.addTracks,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                widget.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(onPressed: add, child: addLabel),
            ),
          ],
        ),
        body: SafeArea(top: false, child: body),
      );
    }
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        Expanded(child: body),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.cancelButton),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: add, child: addLabel),
            ],
          ),
        ),
      ],
    );
  }
}

/// « Tout sélectionner » for the songs shown (three states), and how many
/// are ticked in all.
class _SelectAll extends StatelessWidget {
  const _SelectAll({
    required this.shown,
    required this.tickedShown,
    required this.ticked,
    required this.onChanged,
  });

  final int shown;
  final int tickedShown;
  final int ticked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final all = tickedShown == shown;
    return InkWell(
      onTap: () => onChanged(!all),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
        child: Row(
          children: [
            Checkbox(
              tristate: true,
              value: all ? true : (tickedShown == 0 ? false : null),
              onChanged: (_) => onChanged(!all),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(l10n.selectAll, style: theme.textTheme.titleSmall),
            ),
            if (ticked > 0)
              Text(
                l10n.selectedCount(ticked),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One song to tick: its cover (or an icon), title, « Artiste · FORMAT »;
/// tinted when ticked.
class _PickRow extends StatelessWidget {
  const _PickRow({
    super.key,
    required this.pickable,
    required this.ticked,
    required this.artwork,
    required this.onChanged,
  });

  final PickableTrack pickable;
  final bool ticked;
  final ImageProvider Function(String artwork)? artwork;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final track = pickable.track;
    final format = track.formatName.toUpperCase();
    final video = track.format == MediaFormat.mp4;
    final icon = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(
        video ? Icons.movie_outlined : Icons.music_note_outlined,
        size: 20,
        color: scheme.onSurfaceVariant,
      ),
    );
    return CheckboxListTile(
      value: ticked,
      onChanged: (on) => onChanged(on ?? false),
      // A light tint, the text as it is: readable in both themes.
      tileColor: ticked ? scheme.primary.withValues(alpha: 0.10) : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      secondary: switch ((pickable.cover, artwork)) {
        (final cover?, final artwork?) => ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image(
            image: artwork(cover),
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => icon,
          ),
        ),
        _ => icon,
      },
      title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        switch (pickable.artist) {
          final artist? => '$artist · $format',
          null => format,
        },
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

const _newPlaylist = #newPlaylist;

Future<(int, String)?> _create(BuildContext context, Ka7Store store) async {
  final l10n = AppLocalizations.of(context);
  final name = await askPlaylistName(
    context,
    title: l10n.newPlaylist,
    action: l10n.createButton,
  );
  if (name == null) return null;
  return (await store.createPlaylist(name), name);
}

/// A playlist's name, typed in a dialog; null when cancelled or empty.
Future<String?> askPlaylistName(
  BuildContext context, {
  required String title,
  required String action,
  String initial = '',
}) async {
  final name = await showDialog<String>(
    context: context,
    builder: (context) =>
        _NameDialog(title: title, action: action, initial: initial),
  );
  final trimmed = name?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// Owns its field: disposed with the dialog, after its closing animation.
class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.action,
    required this.initial,
  });

  final String title;
  final String action;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _field = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _field,
        autofocus: true,
        decoration: InputDecoration(labelText: l10n.playlistName),
        onSubmitted: (text) => Navigator.of(context).pop(text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancelButton),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_field.text),
          child: Text(widget.action),
        ),
      ],
    );
  }
}
