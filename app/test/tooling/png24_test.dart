import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import '../../tool/screenshots/png24.dart';

void main() {
  // 2 × 2: red, green / blue, half-transparent white over nothing.
  final rgba = Uint8List.fromList([
    255, 0, 0, 255, 0, 255, 0, 255, //
    0, 0, 255, 255, 255, 255, 255, 128,
  ]);

  test('24-bit RGB, no alpha: what the stores ask', () {
    final png = encodePng24(2, 2, rgba);

    expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final info = pngInfo(png);
    expect(info.width, 2);
    expect(info.height, 2);
    expect(info.bitDepth, 8);
    expect(info.colorType, 2); // RGB
  });

  test('every chunk has a right checksum', () {
    expect(pngChecksumsOk(encodePng24(2, 2, rgba)), isTrue);
    final broken = encodePng24(2, 2, rgba)..[20] ^= 1;
    expect(pngChecksumsOk(broken), isFalse);
  });

  test('pngInfo reads a PNG written by Flutter too (RGBA)', () {
    // 1 × 1 RGBA PNG.
    final flutterPng = base64Png;
    expect(pngInfo(flutterPng).colorType, 6);
  });

  testWidgets('decodes back to the same colours', (tester) async {
    final pixels = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(encodePng24(2, 2, rgba));
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData();
      return data!.buffer.asUint8List();
    });

    expect(pixels!.sublist(0, 12), [
      255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, //
    ]);
    // Alpha dropped: the white is opaque.
    expect(pixels.sublist(12), [255, 255, 255, 255]);
  });

  test('a file on disk can be checked', () {
    final file = File('${Directory.systemTemp.createTempSync().path}/a.png')
      ..writeAsBytesSync(encodePng24(2, 2, rgba));
    expect(pngInfo(file.readAsBytesSync()).colorType, 2);
  });
}

/// A 1 × 1 RGBA PNG.
final base64Png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);
