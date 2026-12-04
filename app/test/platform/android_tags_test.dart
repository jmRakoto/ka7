import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka7/platform/android_tags.dart';
import 'package:ka7_core/ka7_core.dart';

const _channel = MethodChannel('mg.rakoto.ka7/tags');
const _uri = 'content://media/external/audio/media/42';
const _edit = TagEdit(title: 'Ravorona', artist: 'Mahaleo');

/// ffprobe's answer for a 3 s MP3 with [tags].
String _probe(Map<String, String> tags) => jsonEncode({
  'streams': [
    {
      'index': 0,
      'codec_type': 'audio',
      'disposition': {'attached_pic': 0},
    },
  ],
  'format': {'duration': '3.0', 'tags': tags},
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory work;
  late List<String> calls;
  late List<List<String>> runs;
  late Map<String, Object? Function(MethodCall)> answers;
  late String? stored;
  var readBack = {'title': 'Ravorona', 'artist': 'Mahaleo'};

  final track = LibraryTrack(
    id: '42',
    title: 'Old',
    format: 'mp3',
    location: _uri,
    added: DateTime.utc(2026, 12, 3),
  );

  setUp(() {
    work = Directory.systemTemp.createTempSync('ka7_android_tags_');
    calls = [];
    runs = [];
    stored = null;
    readBack = {'title': 'Ravorona', 'artist': 'Mahaleo'};
    answers = {
      'ask': (_) => 'granted',
      'fetch': (call) {
        final path = '${work.path}/42.mp3';
        File(path).writeAsStringSync('old');
        return path;
      },
      'store': (call) {
        stored = File(call.arguments['path'] as String).readAsStringSync();
        return null;
      },
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call.method);
          return answers[call.method]!(call);
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
    work.deleteSync(recursive: true);
  });

  /// ffmpeg writes « new » to its output; ffprobe reads [readBack] on a
  /// written copy.
  Future<ProcessResult> tools(String executable, List<String> args) async {
    runs.add([executable, ...args]);
    final path = args.last;
    if (executable.endsWith('libffmpeg.so')) {
      File(path).writeAsStringSync('new');
      return ProcessResult(1, 0, '', '');
    }
    final copy = path.contains('.ka7-tags.');
    return ProcessResult(1, 0, _probe(copy ? readBack : {'title': 'Old'}), '');
  }

  AndroidTagWriter writer() =>
      AndroidTagWriter(run: tools, nativeDir: () async => '/lib/x86_64');

  test('asks, works on a copy, then rewrites the original', () async {
    final result = await writer().write(track, _edit);

    expect(calls, ['ask', 'fetch', 'store']);
    expect(stored, 'new');
    expect(result, _edit.applyTo(track));
    expect(runs.map((r) => r.first), [
      '/lib/x86_64/libffprobe.so',
      '/lib/x86_64/libffmpeg.so',
      '/lib/x86_64/libffprobe.so',
    ]);
    expect(work.listSync(), isEmpty, reason: 'copies cleaned up');
  });

  test('store gets the address and a backup of the original', () async {
    late Map<Object?, Object?> asked;
    answers['store'] = (call) {
      asked = call.arguments as Map<Object?, Object?>;
      expect(File(asked['backup']! as String).readAsStringSync(), 'old');
      return null;
    };
    await writer().write(track, _edit);
    expect(asked['uri'], _uri);
  });

  test('refused by the user: nothing touched', () async {
    answers['ask'] = (_) => 'denied';
    await expectLater(
      writer().write(track, _edit),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.permissionDenied,
        ),
      ),
    );
    expect(calls, ['ask']);
    expect(runs, isEmpty);
  });

  test('a copy that reads wrong: the original is not rewritten', () async {
    readBack = {'title': 'Ravorona', 'artist': 'Mahale'};
    await expectLater(
      writer().write(track, _edit),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.verifyFailed,
        ),
      ),
    );
    expect(calls, ['ask', 'fetch']);
    expect(work.listSync(), isEmpty);
  });

  test('a file gone from the phone', () async {
    answers['fetch'] = (_) =>
        throw PlatformException(code: 'missing', message: 'no such file');
    await expectLater(
      writer().write(track, _edit),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.fileMissing,
        ),
      ),
    );
  });

  test('rewriting the original failed (put back by Android)', () async {
    answers['store'] = (_) =>
        throw PlatformException(code: 'store', message: 'disk full');
    await expectLater(
      writer().write(track, _edit),
      throwsA(
        isA<TagWriteFailure>()
            .having((f) => f.reason, 'reason', TagWriteError.unknown)
            .having((f) => f.message, 'message', contains('disk full')),
      ),
    );
    expect(work.listSync(), isEmpty);
  });

  test('a format Ka7 cannot tag: refused before asking', () async {
    await expectLater(
      writer().write(track.copyWith(format: 'wav'), _edit),
      throwsA(
        isA<TagWriteFailure>().having(
          (f) => f.reason,
          'reason',
          TagWriteError.unsupportedFormat,
        ),
      ),
    );
    expect(calls, isEmpty);
  });
}
