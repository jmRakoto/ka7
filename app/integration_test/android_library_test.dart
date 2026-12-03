// Real MediaStore read on an Android device: run by
// tool/android/check_library.sh, which puts a tagged song in
// Music/Ka7Check/ and answers the permission question.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ka7/platform/android_library.dart';
import 'package:ka7_core/ka7_core.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final source = AndroidLibrarySource();

  testWidgets('reads the songs of the phone once allowed', (tester) async {
    expect(await source.access(), LibraryAccess.denied);
    final before = await source.tracks();
    expect(before.where((t) => t.title == 'Ka7 Library Check'), isEmpty);

    expect(await source.requestAccess(), LibraryAccess.granted);
    expect(await source.access(), LibraryAccess.granted);

    final track = (await source.tracks()).singleWhere(
      (t) => t.title == 'Ka7 Library Check',
    );
    expect(track.artist, 'Ka7 Test Band');
    expect(track.album, 'Check Album');
    expect(track.trackNumber, 4);
    expect(track.year, 2024);
    expect(track.format, 'mp3');
    expect(track.duration!.inSeconds, inInclusiveRange(4, 6));
    expect(track.location, startsWith('content://media/external/audio/'));
    expect(track.fromKa7, isFalse);
    expect(track.added.year, greaterThanOrEqualTo(2026));
  });
}
