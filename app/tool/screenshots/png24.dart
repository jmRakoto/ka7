import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const _signature = [137, 80, 78, 71, 13, 10, 26, 10];

/// [rgba] (as `ui.ImageByteFormat.rawRgba` gives it) as a PNG without
/// alpha: 8-bit RGB, what app stores ask for screenshots. Alpha is dropped,
/// not blended: screens are opaque.
Uint8List encodePng24(int width, int height, Uint8List rgba) {
  final rows = BytesBuilder(copy: false);
  for (var y = 0; y < height; y++) {
    final row = Uint8List(1 + width * 3); // Filter 0: none.
    for (var x = 0; x < width; x++) {
      final from = (y * width + x) * 4;
      row.setRange(1 + x * 3, 4 + x * 3, rgba, from);
    }
    rows.add(row);
  }
  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // Bit depth.
    ..setUint8(9, 2); // RGB; compression, filter, interlace: 0.
  return (BytesBuilder(copy: false)
        ..add(_signature)
        ..add(_chunk('IHDR', header.buffer.asUint8List()))
        ..add(_chunk('IDAT', ZLibEncoder(level: 9).convert(rows.takeBytes())))
        ..add(_chunk('IEND', const [])))
      .takeBytes();
}

/// What a PNG's header says; [colorType] 2 = RGB, 6 = RGBA.
typedef PngInfo = ({int width, int height, int bitDepth, int colorType});

PngInfo pngInfo(Uint8List png) {
  final data = ByteData.sublistView(png);
  return (
    width: data.getUint32(16),
    height: data.getUint32(20),
    bitDepth: png[24],
    colorType: png[25],
  );
}

/// Whether each chunk's CRC matches its type and data.
bool pngChecksumsOk(Uint8List png) {
  final data = ByteData.sublistView(png);
  var at = _signature.length;
  while (at + 12 <= png.length) {
    final length = data.getUint32(at);
    final end = at + 8 + length;
    if (end + 4 > png.length) return false;
    if (_crc32(png.sublist(at + 4, end)) != data.getUint32(end)) return false;
    at = end + 4;
  }
  return at == png.length;
}

List<int> _chunk(String type, List<int> body) {
  final typed = [...ascii.encode(type), ...body];
  final out = ByteData(12 + body.length)..setUint32(0, body.length);
  final bytes = out.buffer.asUint8List()..setRange(4, 8 + body.length, typed);
  out.setUint32(8 + body.length, _crc32(typed));
  return bytes;
}

final _table = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = c & 1 == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc = _table[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return crc ^ 0xFFFFFFFF;
}
