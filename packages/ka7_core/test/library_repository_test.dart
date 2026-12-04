import 'dart:async';

import 'package:ka7_core/ka7_core.dart';
import 'package:ka7_core/testing.dart';
import 'package:test/test.dart';

LibraryTrack _track(String id) => LibraryTrack(
  id: id,
  title: 'Track $id',
  format: 'mp3',
  location: '/music/$id.mp3',
  added: DateTime.utc(2026, 12, 3),
);

/// A source whose reads end when the test says so.
class _GatedSource implements LibrarySource {
  final reads = <Completer<List<LibraryTrack>>>[];

  @override
  Future<LibraryAccess> access() async => LibraryAccess.granted;

  @override
  Future<LibraryAccess> requestAccess() async => LibraryAccess.granted;

  @override
  Future<List<LibraryTrack>> tracks() {
    final read = Completer<List<LibraryTrack>>();
    reads.add(read);
    return read.future;
  }
}

void main() {
  test('shows the index before the source is read', () async {
    final source = _GatedSource();
    final repository = LibraryRepository(
      source: source,
      index: FakeLibraryIndex([_track('a')]),
    );
    final seen = <List<LibraryTrack>>[];
    repository.changes.listen(seen.add);

    final opening = repository.open();
    await pumpEventQueue();
    expect(repository.tracks, [_track('a')]);
    expect(seen, [
      [_track('a')],
    ]);

    source.reads.single.complete([_track('a'), _track('b')]);
    await opening;
    await pumpEventQueue();
    expect(repository.tracks, [_track('a'), _track('b')]);
    expect(seen.last, [_track('a'), _track('b')]);
  });

  test('nothing known until the index is read', () {
    final repository = LibraryRepository(
      source: FakeLibrarySource(),
      index: FakeLibraryIndex(),
    );
    expect(repository.tracks, isNull);
  });

  test('a read keeps the index up to date: added and removed', () async {
    final index = FakeLibraryIndex([_track('a'), _track('b')]);
    final repository = LibraryRepository(
      source: FakeLibrarySource(library: [_track('b'), _track('c')]),
      index: index,
    );
    await repository.open();
    expect(repository.tracks, [_track('b'), _track('c')]);
    expect(index.stored, [_track('b'), _track('c')]);
  });

  test('a read that changes nothing writes nothing', () async {
    final index = FakeLibraryIndex([_track('a')]);
    final repository = LibraryRepository(
      source: FakeLibrarySource(library: [_track('a')]),
      index: index,
    );
    final seen = <List<LibraryTrack>>[];
    repository.changes.listen(seen.add);
    await repository.open();
    await pumpEventQueue();
    expect(index.writes, 0);
    expect(seen, hasLength(1));
  });

  test('a failing source leaves the index as it was', () async {
    final source = _GatedSource();
    final index = FakeLibraryIndex([_track('a')]);
    final repository = LibraryRepository(source: source, index: index);
    final opening = repository.open();
    await pumpEventQueue();
    source.reads.single.completeError(StateError('MediaStore gone'));
    await opening;
    expect(repository.tracks, [_track('a')]);
    expect(index.stored, [_track('a')]);
  });

  test('a refresh shows a file just downloaded', () async {
    final source = FakeLibrarySource(library: [_track('a')]);
    final repository = LibraryRepository(
      source: source,
      index: FakeLibraryIndex(),
    );
    await repository.open();
    source.library = [_track('a'), _track('new')];
    await repository.refresh();
    expect(repository.tracks, [_track('a'), _track('new')]);
  });

  test('refreshes asked during a read give one more read', () async {
    final source = _GatedSource();
    final repository = LibraryRepository(
      source: source,
      index: FakeLibraryIndex(),
    );
    final opening = repository.open();
    await pumpEventQueue();
    final first = repository.refresh();
    final second = repository.refresh();
    source.reads[0].complete([_track('a')]);
    await pumpEventQueue();
    expect(source.reads, hasLength(2));
    source.reads[1].complete([_track('a'), _track('b')]);
    await Future.wait([opening, first, second]);
    expect(source.reads, hasLength(2));
    expect(repository.tracks, [_track('a'), _track('b')]);
  });

  group('put', () {
    test('one track changed: shown and kept at once', () async {
      final index = FakeLibraryIndex();
      final repository = LibraryRepository(
        source: FakeLibrarySource(library: [_track('a'), _track('b')]),
        index: index,
      );
      await repository.open();
      final shown = <List<LibraryTrack>>[];
      repository.changes.listen(shown.add);
      final renamed = _track('b').copyWith(title: 'Iarivo');

      await repository.put(renamed);
      await pumpEventQueue();

      expect(repository.tracks, [_track('a'), renamed]);
      expect(index.stored, [_track('a'), renamed]);
      expect(shown.last, [_track('a'), renamed]);
    });

    test('a track not known: nothing changes', () async {
      final index = FakeLibraryIndex();
      final repository = LibraryRepository(
        source: FakeLibrarySource(library: [_track('a')]),
        index: index,
      );
      await repository.open();
      final writes = index.writes;

      await repository.put(_track('gone'));

      expect(repository.tracks, [_track('a')]);
      expect(index.writes, writes);
    });
  });
}
