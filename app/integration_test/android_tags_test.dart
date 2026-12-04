// Real tag writing on an Android device (KA-29): run by
// tool/android/check_tags.sh, which puts songs of « another app » (adb) in
// Music/Ka7TagCheck/ and answers the system questions: « Allow » for the
// library access and the first three files, « Deny » for the last one.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'dart:io';

import 'package:ka7/platform/android_library.dart';
import 'package:ka7/platform/android_tags.dart';
import 'package:ka7_core/ka7_core.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final library = AndroidLibrarySource();
  final writer = AndroidTagWriter(
    run: Process.run,
    nativeDir: androidNativeDir,
  );

  Future<LibraryTrack> song(String title) async =>
      (await library.tracks()).singleWhere((t) => t.title == title);

  testWidgets('rewrites songs of another app once allowed', (tester) async {
    expect(await library.requestAccess(), LibraryAccess.granted);

    for (final format in ['mp3', 'm4a', 'flac']) {
      final before = await song('Check $format');
      final edit = TagEdit(
        title: 'Ravorona $format',
        artist: 'Mahaleo',
        album: 'Volume 1',
        trackNumber: 3,
        year: 1977,
      );
      final written = await writer.write(before, edit);
      expect(written.title, 'Ravorona $format');

      final after = await song('Ravorona $format');
      expect(after.id, before.id, reason: format);
      expect(after.artist, 'Mahaleo', reason: format);
      expect(after.album, 'Volume 1', reason: format);
      expect(after.trackNumber, 3, reason: format);
      expect(after.year, 1977, reason: format);
      expect(
        (after.duration! - before.duration!).abs(),
        lessThan(const Duration(milliseconds: 500)),
        reason: format,
      );
    }

    final refused = await song('Check deny');
    await expectLater(
      writer.write(refused, const TagEdit(title: 'Changed')),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.permissionDenied,
        ),
      ),
    );
    expect((await song('Check deny')).artist, 'Before');
  });
}
