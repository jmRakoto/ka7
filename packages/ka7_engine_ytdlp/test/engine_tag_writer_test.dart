import 'dart:io';

import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_engine_ytdlp/ka7_engine_ytdlp.dart';
import 'package:test/test.dart';

class _Setup implements EngineSetup {
  _Setup(this.status);
  final EngineStatus status;

  @override
  Future<EngineStatus> check() async => status;

  @override
  Stream<double> install(EngineTool tool) => const Stream.empty();
}

void main() {
  final track = LibraryTrack(
    id: '/m/a.mp3',
    title: 'a',
    format: 'mp3',
    location: '/nowhere/a.mp3',
    added: DateTime.utc(2026, 12, 3),
  );

  test('without ffmpeg: the tool is missing', () async {
    await expectLater(
      EngineTagWriter(
        _Setup(const EngineStatus(ytDlp: '/y')),
        run: Process.run,
      ).write(track, const TagEdit(title: 'b')),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.toolMissing,
        ),
      ),
    );
  });

  test('with ffmpeg: writes with it (here, the file is gone)', () async {
    await expectLater(
      EngineTagWriter(
        _Setup(const EngineStatus(ffmpeg: '/opt/ffmpeg')),
        run: Process.run,
      ).write(track, const TagEdit(title: 'b')),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.fileMissing,
        ),
      ),
    );
  });
}
