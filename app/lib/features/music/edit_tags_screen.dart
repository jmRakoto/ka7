import 'dart:io';

import 'package:flutter/material.dart';
import 'package:ka7_core/ka7_core.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/ka7_page.dart';
import 'album_cover.dart';

/// « Modifier les infos » of a song: its cover and tags, written into the
/// file. Pops with the track as it reads afterwards; null when cancelled.
class EditTagsScreen extends StatefulWidget {
  const EditTagsScreen({
    super.key,
    required this.track,
    required this.writer,
    this.pickImage,
    this.artwork,
  });

  final LibraryTrack track;
  final TagWriter writer;

  /// A picture for the cover; null: the cover cannot be changed.
  final Future<String?> Function()? pickImage;
  final ImageProvider Function(String artwork)? artwork;

  @override
  State<EditTagsScreen> createState() => _EditTagsScreenState();
}

class _EditTagsScreenState extends State<EditTagsScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.track.title);
  late final _artist = TextEditingController(text: widget.track.artist);
  late final _album = TextEditingController(text: widget.track.album);
  late final _number = TextEditingController(
    text: widget.track.trackNumber?.toString(),
  );
  late final _year = TextEditingController(text: widget.track.year?.toString());
  ArtworkEdit _artwork = const KeepArtwork();
  var _saving = false;
  String? _failure;

  @override
  void dispose() {
    for (final controller in [_title, _artist, _album, _number, _year]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// The cover as it will be.
  ImageProvider? get _cover => switch (_artwork) {
    ReplaceArtwork(:final imagePath) => FileImage(File(imagePath)),
    RemoveArtwork() => null,
    KeepArtwork() => switch ((widget.track.artwork, widget.artwork)) {
      (final cover?, final artwork?) => artwork(cover),
      _ => null,
    },
  };

  bool get _hasCover => switch (_artwork) {
    ReplaceArtwork() => true,
    RemoveArtwork() => false,
    KeepArtwork() => widget.track.artwork != null,
  };

  Future<void> _pick() async {
    final picked = await widget.pickImage!();
    if (picked != null && mounted) {
      setState(() => _artwork = ReplaceArtwork(picked));
    }
  }

  static String? _text(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _failure = null;
    });
    final edit = TagEdit(
      title: _title.text.trim(),
      artist: _text(_artist),
      album: _text(_album),
      trackNumber: int.tryParse(_number.text.trim()),
      year: int.tryParse(_year.text.trim()),
      artwork: _artwork,
    );
    try {
      final written = await widget.writer.write(widget.track, edit);
      if (mounted) Navigator.of(context).pop(written);
    } on TagWriteFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failure = _failureText(l10n, failure.reason);
      });
    }
  }

  static String _failureText(AppLocalizations l10n, TagWriteError reason) =>
      switch (reason) {
        TagWriteError.unsupportedFormat => l10n.tagsFormatUnsupported,
        TagWriteError.fileMissing => l10n.tagsFileMissing,
        TagWriteError.permissionDenied => l10n.tagsPermissionDenied,
        TagWriteError.verifyFailed => l10n.tagsVerifyFailed,
        TagWriteError.toolMissing => l10n.tagsToolMissing,
        TagWriteError.unknown => l10n.tagsUnknown,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final android = theme.platform == TargetPlatform.android;
    String? number(String? value) =>
        (value ?? '').trim().isEmpty || int.tryParse(value!.trim()) != null
        ? null
        : l10n.tagsNotANumber;
    Widget field(
      TextEditingController controller,
      String label, {
      bool digits = false,
      String? Function(String?)? validator,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        enabled: !_saving,
        keyboardType: digits ? TextInputType.number : null,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(labelText: label),
        validator: validator ?? (digits ? number : null),
      ),
    );
    return Scaffold(
      body: Form(
        key: _form,
        child: Ka7Page(
          title: l10n.editTags,
          showBack: true,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AlbumCover(image: _cover, size: 120),
                const SizedBox(width: 16),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.pickImage != null)
                        OutlinedButton.icon(
                          onPressed: _saving ? null : _pick,
                          icon: const Icon(Icons.image_outlined),
                          label: Text(l10n.changeCover),
                        ),
                      if (_hasCover)
                        TextButton.icon(
                          onPressed: _saving
                              ? null
                              : () => setState(
                                  () => _artwork = const RemoveArtwork(),
                                ),
                          icon: const Icon(Icons.hide_image_outlined),
                          label: Text(l10n.removeCover),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            field(
              _title,
              l10n.tagTitle,
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? l10n.tagsTitleEmpty : null,
            ),
            field(_artist, l10n.tagArtist),
            field(_album, l10n.tagAlbum),
            Row(
              children: [
                Expanded(
                  child: field(_number, l10n.tagTrackNumber, digits: true),
                ),
                const SizedBox(width: 12),
                Expanded(child: field(_year, l10n.tagYear, digits: true)),
              ],
            ),
            const SizedBox(height: 4),
            Text(l10n.tagsFile, style: theme.textTheme.labelMedium),
            SelectableText(
              widget.track.location,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(l10n.tagsFormat, style: theme.textTheme.labelMedium),
            Text(
              widget.track.format.toUpperCase(),
              style: theme.textTheme.bodySmall,
            ),
            if (android) ...[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.tagsAndroidNote,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            if (_failure case final failure?) ...[
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                color: scheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline, color: scheme.onErrorContainer),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '$failure ${l10n.tagsFileKept}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: Text(l10n.cancelButton),
                ),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? l10n.tagsSaving : l10n.saveButton),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
