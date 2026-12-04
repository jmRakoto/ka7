import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A picture whose bytes [load] gives for [address]: an album's cover read
/// by Android, or the one inside a music file read by ffmpeg.
///
/// No bytes: an error (the image's `errorBuilder` shows instead), and the
/// address is not asked again until [evict].
@immutable
class LoadedImage extends ImageProvider<LoadedImage> {
  const LoadedImage(this.address, this.load);

  final String address;
  final Future<Uint8List?> Function(String address) load;

  /// Asked once with nothing to show: a list of albums without covers
  /// must not ask again at every build.
  static final _missing = <LoadedImage>{};

  /// Every address may be asked again (tests start afresh).
  @visibleForTesting
  static void forgetMissing() => _missing.clear();

  @override
  Future<LoadedImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    LoadedImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: key._codec(decode),
    scale: 1,
    debugLabel: key.address,
  );

  Future<ui.Codec> _codec(ImageDecoderCallback decode) async {
    if (_missing.contains(this)) throw StateError('No picture for $address');
    final bytes = await load(address);
    if (bytes == null || bytes.isEmpty) {
      _missing.add(this);
      throw StateError('No picture for $address');
    }
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  /// Forgotten, missing or not: read again next time (its cover changed).
  @override
  Future<bool> evict({
    ImageCache? cache,
    ImageConfiguration configuration = ImageConfiguration.empty,
  }) {
    _missing.remove(this);
    return super.evict(cache: cache, configuration: configuration);
  }

  @override
  bool operator ==(Object other) =>
      other is LoadedImage && other.address == address && other.load == load;

  @override
  int get hashCode => Object.hash(address, load);

  @override
  String toString() => 'LoadedImage("$address")';
}
