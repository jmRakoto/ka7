import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/widgets/loaded_image.dart';

/// A 1×1 transparent PNG.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  late List<String> asked;
  late Map<String, Uint8List?> covers;

  setUp(() {
    asked = [];
    covers = {'/a.mp3': _png, '/none.mp3': null};
    imageCache.clear();
    LoadedImage.forgetMissing();
  });

  Future<Uint8List?> load(String address) async {
    asked.add(address);
    return covers[address];
  }

  Widget image(String address) => MaterialApp(
    home: Image(
      image: LoadedImage(address, load),
      errorBuilder: (_, _, _) => const Text('no cover'),
    ),
  );

  testWidgets('shows the bytes loaded for its address', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(image('/a.mp3'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('no cover'), findsNothing);
    final raw = tester.widget<RawImage>(find.byType(RawImage));
    expect(raw.image, isNotNull);
    expect(asked, ['/a.mp3']);
  });

  testWidgets('nothing loaded: the error builder', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(image('/none.mp3'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('no cover'), findsOneWidget);
  });

  testWidgets('a missing cover is asked once, not at every build', (
    tester,
  ) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() async {
        await tester.pumpWidget(image(i.isEven ? '/none.mp3' : '/a.mp3'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
    }

    expect(asked.where((a) => a == '/none.mp3'), hasLength(1));
  });

  testWidgets('evicted: asked again (a cover just changed)', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(image('/none.mp3'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    covers['/none.mp3'] = _png;
    await LoadedImage('/none.mp3', load).evict();
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await tester.pumpWidget(image('/none.mp3'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(asked, ['/none.mp3', '/none.mp3']);
    expect(find.text('no cover'), findsNothing);
  });

  test('equal by address and loader', () {
    expect(LoadedImage('/a.mp3', load), LoadedImage('/a.mp3', load));
    expect(LoadedImage('/a.mp3', load), isNot(LoadedImage('/b.mp3', load)));
  });
}
