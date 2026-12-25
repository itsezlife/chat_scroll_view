/// The attach draft on the host's storage: what survives a restart, where a
/// long recipe is kept, and when an edit's files are let go.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

const _chat = 'chat-7';

void main() {
  late FakeKeyValueStore storage;
  late FakeDraftFiles files;
  late AttachDraftStore store;

  // A process of its own over the same disk.
  AttachDraftStore started() => AttachDraftStore(storage, files: files);

  setUp(() {
    storage = FakeKeyValueStore();
    files = FakeDraftFiles();
    store = started();
  });

  EditFile file(String name) => files.put(name);

  AttachItem edited(
    String id, {
    List<int> recipe = const [1, 2, 3],
    List<EditFile> owns = const [],
  }) => AttachItems.photo(id).copyWith(
    edits: ItemEdits(recipe: recipe, files: owns),
    derived: DerivedOutput(localKey: 'local:$id'),
  );

  AttachDraft draft(List<AttachItem> items) => AttachDraft(items: items);

  Uint8List long([int fill = 1]) =>
      Uint8List(AttachDraftStore.defaultInlineRecipeLimit + 1)
        ..fillRange(0, AttachDraftStore.defaultInlineRecipeLimit + 1, fill);

  String record() =>
      storage.entries['attach_model:draft.$_chat']?.value ??
      (throw StateError('no record'));

  Future<void> putRecord(String value, {int version = 1}) => storage.write(
    AttachDraftStore.namespace,
    'draft.$_chat',
    StoredValue(value, version: version),
  );

  group('a restart', () {
    test('an accepted edit survives', () async {
      final photo = AttachItems.photo('p');
      final edits = ItemEdits(
        recipe: const [0, 127, 255],
        settings: const [4, 5],
        files: [file('render.jpg'), file('mask.png')],
        overlay: EditFile('mask.png'),
        motion: const [0, 128, 255],
      );
      const derived = DerivedOutput(
        localKey: 'local:render',
        thumbnailKey: 'local:thumb',
        coverKey: 'local:cover',
        kind: AttachKind.video,
        dimensions: AttachDimensions(800, 600),
        duration: Duration(microseconds: 1500001),
        byteSize: 4321,
        muted: true,
        animated: true,
      );
      final before =
          AttachSelection(
              policy: const AttachPolicy.android(),
              limits: const AttachLimits(),
            )
            ..toggle(photo)
            ..update(
              photo.id,
              (item) => item.copyWith(edits: edits, derived: derived),
            );
      await store.write(_chat, before.draft);

      final read = await started().read(_chat);
      final after = AttachSelection(
        policy: const AttachPolicy.android(),
        limits: const AttachLimits(),
      )..restoreDraft(read!);

      final item = after.items.single;
      expect(item.edits, edits);
      expect(item.derived, derived);
      expect(item, before.items.single);
      expect(files.names, {'render.jpg', 'mask.png'});
    });

    test('every field of every kind of item survives, in order', () async {
      final whole = AttachDraft(
        caption: RichText('all of them', const [Entity(0, 3, EntityKind.bold)]),
        items: [
          AttachItem(
            id: const AttachItemId('library:1'),
            source: const AttachSource.library('1'),
            kind: AttachKind.video,
            facts: AttachFacts(
              byteSize: 12,
              dimensions: const AttachDimensions(3, 4),
              duration: const Duration(microseconds: 5),
              mimeType: 'video/mp4',
              name: 'clip.mp4',
              modified: DateTime.utc(2026, 12, 24, 1, 2, 3, 4, 5),
            ),
            spoiler: true,
            timer: const AttachTimer.once(),
            caption: const RichText.plain('own'),
          ),
          AttachItem(
            id: const AttachItemId('file'),
            source: const AttachSource.file('/a/b.pdf'),
            kind: AttachKind.file,
            facts: AttachFacts(modified: DateTime(2026, 12, 24)),
            timer: const AttachTimer.after(Duration(seconds: 30)),
          ),
          const AttachItem(
            id: AttachItemId('blob'),
            source: AttachSource.blob('blob:1'),
            kind: AttachKind.audio,
          ),
          const AttachItem(
            id: AttachItemId('captured'),
            source: AttachSource.captured('local:c'),
            kind: AttachKind.photo,
          ),
          const AttachItem(
            id: AttachItemId('pasted'),
            source: AttachSource.pasted('local:p'),
            kind: AttachKind.animation,
          ),
        ],
      );
      await store.write(_chat, whole);

      expect(await started().read(_chat), whole);
    });

    test('drafts of two chats are apart', () async {
      await store.write('a', draft([edited('p')]));
      await store.write('b', draft([edited('q')]));

      expect(await started().read('a'), draft([edited('p')]));
      expect(await started().read('b'), draft([edited('q')]));
      expect(await started().read('c'), isNull);
    });
  });

  group('a long recipe', () {
    test('goes to a file, and the record keeps its name', () async {
      final item = edited('p', recipe: long());
      await store.write(_chat, draft([item]));

      expect(files.names, hasLength(1));
      expect(files.bytesOf(files.names.single), long());
      expect(record().length, lessThan(1000));
      expect(await started().read(_chat), draft([item]));
    });

    test('comes back with its settings, files, overlay and motion', () async {
      final whole = ItemEdits(
        recipe: long(),
        settings: const [4],
        files: [file('cover.jpg'), file('overlay.png')],
        overlay: EditFile('overlay.png'),
        motion: const [7],
      );
      await store.write(
        _chat,
        draft([AttachItems.video('v').copyWith(edits: whole)]),
      );
      expect((await started().read(_chat))!.items.single.edits, whole);
    });

    test('a recipe at the limit stays in the record', () async {
      final item = edited(
        'p',
        recipe: Uint8List(AttachDraftStore.defaultInlineRecipeLimit),
      );
      await store.write(_chat, draft([item]));

      expect(files.names, isEmpty);
      expect(await started().read(_chat), draft([item]));
    });

    test('a 1000-stroke drawing on each of ten photos keeps the record '
        'small', () async {
      // The size the recipe's codec measured for 1000 strokes of 45 points.
      final drawing = Uint8List(626 * 1024);
      final items = [
        for (var i = 0; i < 10; i++) edited('p$i', recipe: drawing),
      ];
      await store.write(_chat, draft(items));

      expect(record().length, lessThan(10 * 1024));
      expect(await started().read(_chat), draft(items));
    });

    test('is written once while it stays the same', () async {
      final item = edited('p', recipe: long());
      await store.write(_chat, draft([item]));
      await store.write(_chat, draft([item.copyWith(spoiler: true)]));
      expect(files.writeCount, 1);

      // A process that has read the draft knows its files too.
      final next = started();
      final read = await next.read(_chat);
      await next.write(
        _chat,
        AttachDraft(items: read!.items, caption: const RichText.plain('x')),
      );
      expect(files.writeCount, 1);
      expect((await started().read(_chat))!.items, read.items);
    });

    test('changed goes to a new file and the old one is let go', () async {
      await store.write(_chat, draft([edited('p', recipe: long())]));
      final old = files.names.single;
      await store.write(_chat, draft([edited('p', recipe: long(2))]));

      expect(files.names, hasLength(1));
      expect(files.names.single, isNot(old));
      expect(
        await started().read(_chat),
        draft([edited('p', recipe: long(2))]),
      );
    });

    test('whose file is gone reads as an item with no edits', () async {
      final events = RecordingDiagnostics.install();
      await store.write(
        _chat,
        draft([edited('p', recipe: long()), edited('q')]),
      );
      await files.delete(EditFile(files.names.single));

      final unedited = <String>[];
      expect(
        await started().read(
          _chat,
          onEditsLost: (item) => unedited.add(item.id.value),
        ),
        draft([AttachItems.photo('p'), edited('q')]),
      );
      expect(unedited, ['p']);
      expect(events.whereOp(AttachDraftOp.recipeMissing), hasLength(1));
    });

    test('that cannot be read fails the read and loses nothing', () async {
      await store.write(_chat, draft([edited('p', recipe: long())]));
      final next = started();
      files.failure = Exception('disk');
      await expectLater(next.read(_chat), throwsException);
      files.failure = null;

      expect(await next.read(_chat), draft([edited('p', recipe: long())]));
    });
  });

  group('the files of a result are let go', () {
    for (final (name, change) in <(String, List<AttachItem> Function())>[
      ('when the edits are cleared', () => [AttachItems.photo('p')]),
      ('when another result takes its place', () => [edited('p')]),
      ('when the item is removed', () => [AttachItems.photo('other')]),
      ('when nothing is left', () => []),
    ]) {
      test(name, () async {
        await store.write(
          _chat,
          draft([
            edited('p', recipe: long(), owns: [file('a.jpg'), file('b.png')]),
          ]),
        );
        expect(files.names, hasLength(3));
        // By a process that has not read the draft.
        await started().write(_chat, draft(change()));

        expect(files.names, isEmpty);
      });
    }

    test('when the draft is discarded', () async {
      await store.write(
        _chat,
        draft([
          edited('p', owns: [file('a.jpg')]),
        ]),
      );
      await store.discard(_chat);

      expect(files.names, isEmpty);
      expect(await store.read(_chat), isNull);
      expect(storage.entries, isEmpty);
    });

    test('but not one the next result still owns', () async {
      final kept = file('photo.jpg');
      await store.write(
        _chat,
        draft([
          edited('p', owns: [kept, file('old.jpg')]),
        ]),
      );
      await store.write(
        _chat,
        draft([
          edited('p', recipe: [9], owns: [kept, file('new.jpg')]),
        ]),
      );

      expect(files.names, {'photo.jpg', 'new.jpg'});
    });

    test('only after the record that no longer names them is kept', () async {
      final before = draft([
        edited('p', owns: [file('a.jpg')]),
      ]);
      await store.write(_chat, before);
      storage.failure = Exception('full');

      await expectLater(
        store.write(_chat, draft([edited('p', recipe: long())])),
        throwsException,
      );
      await expectLater(store.discard(_chat), throwsException);
      storage.failure = null;

      expect(files.names, {'a.jpg'}, reason: 'the new recipe file is undone');
      expect(await store.read(_chat), before);
    });

    test('a file that cannot be deleted fails no write', () async {
      final events = RecordingDiagnostics.install();
      await store.write(
        _chat,
        draft([
          edited('p', owns: [file('a.jpg')]),
        ]),
      );
      files.failure = Exception('busy');
      await store.write(_chat, draft([AttachItems.photo('p')]));
      files.failure = null;

      expect(await store.read(_chat), draft([AttachItems.photo('p')]));
      expect(events.whereOp(AttachDraftOp.fileNotReleased), hasLength(1));
    });
  });

  test("a draft handed over leaves its results' files to the caller", () async {
    await store.write(
      _chat,
      draft([
        edited('p', recipe: long(), owns: [file('render.jpg')]),
      ]),
    );

    expect(await started().handOver(_chat), {EditFile('render.jpg')});
    expect(files.names, {'render.jpg'}, reason: 'the recipe file is ours');
    expect(await started().read(_chat), isNull);
    expect(await started().handOver(_chat), isEmpty);
  });

  test('names every file a stored draft holds, for a sweep', () async {
    await store.write(
      _chat,
      draft([
        edited('p', recipe: long(), owns: [file('render.jpg')]),
        edited('q', owns: [file('mask.png')]),
      ]),
    );

    expect((await started().filesOf(_chat)).map((f) => f.name), files.names);
    expect(await started().filesOf('other'), isEmpty);
  });

  test('the files its items were picked as are named, and a draft that cannot '
      'be read is a failure, not an empty answer', () async {
    expect(await store.pathsOf(_chat), isNull);
    await store.write(
      _chat,
      draft([
        edited('p'),
        const AttachItem(
          id: AttachItemId('f'),
          source: AttachSource.file('/work/shot.jpg'),
          kind: AttachKind.photo,
        ),
      ]),
    );
    expect(await started().pathsOf(_chat), {'/work/shot.jpg'});

    await putRecord('{');
    await expectLater(started().pathsOf(_chat), throwsFormatException);
    await putRecord('{}', version: 99);
    await expectLater(started().pathsOf(_chat), throwsFormatException);
  });

  test('calls made at once run in order', () async {
    final done = [
      store.write(_chat, draft([edited('p', recipe: long())])),
      store.write(_chat, draft([edited('p', recipe: long(2))])),
      store.write(_chat, draft([edited('p', recipe: long(3))])),
    ];
    final read = store.read(_chat);
    await done.wait;

    expect(await read, draft([edited('p', recipe: long(3))]));
    expect(files.names, hasLength(1));
  });

  group('a record that does not read', () {
    Map<String, Object?> decoded() =>
        jsonDecode(record()) as Map<String, Object?>;
    Map<String, Object?> firstItem(Map<String, Object?> map) =>
        (map['items']! as List<Object?>).first! as Map<String, Object?>;
    Map<String, Object?> part(Map<String, Object?> map, String key) =>
        map[key]! as Map<String, Object?>;

    for (final (name, damage)
        in <(String, void Function(Map<String, Object?>))>[
          ('no items', (map) => map.remove('items')),
          ('an item with no id', (map) => firstItem(map).remove('id')),
          ('an unknown kind', (map) => firstItem(map)['kind'] = 'hologram'),
          (
            'an unknown source',
            (map) => part(firstItem(map), 'source')['type'] = 'dream',
          ),
          (
            'a negative width',
            (map) => part(firstItem(map), 'facts')['width'] = -1,
          ),
          (
            'a date no calendar holds',
            (map) => part(firstItem(map), 'facts')['modifiedUs'] =
                9000000000000000000,
          ),
          (
            'a recipe that is not base64',
            (map) => part(firstItem(map), 'edits')['recipe'] = '%',
          ),
          (
            'motion that is not base64',
            (map) => part(firstItem(map), 'edits')['motion'] = '%',
          ),
          (
            'edits with no recipe',
            (map) => part(firstItem(map), 'edits').remove('recipe'),
          ),
          (
            'a file name that leaves the directory',
            (map) => part(firstItem(map), 'edits')['files'] = ['../../x'],
          ),
        ]) {
      test('$name fails, and is not written over', () async {
        final events = RecordingDiagnostics.install();
        await store.write(_chat, draft([edited('p')]));
        final map = decoded();
        damage(map);
        await putRecord(jsonEncode(map));

        await expectLater(started().read(_chat), throwsFormatException);
        final event = events.whereOp(AttachDraftOp.draftDecodeFailed).single;
        expect(event.correlation.chatId, _chat);

        final damaged = record();
        await expectLater(
          started().write(_chat, draft([edited('q')])),
          throwsFormatException,
        );
        expect(record(), damaged);
      });
    }

    for (final (name, value, version) in [
      ('text that is not JSON', '{', 1),
      ('another version', '{}', 99),
    ]) {
      test('$name: nothing says what it names, and only a discard ends it, '
          'which leaves its files', () async {
        file('render.jpg');
        await putRecord(value, version: version);

        await expectLater(store.read(_chat), throwsFormatException);
        await expectLater(store.filesOf(_chat), throwsFormatException);
        await expectLater(store.pathsOf(_chat), throwsFormatException);
        await expectLater(store.handOver(_chat), throwsFormatException);

        await store.discard(_chat);
        expect(files.names, {'render.jpg'});
        expect(await store.read(_chat), isNull);
        expect(await store.filesOf(_chat), isEmpty);
      });
    }
  });

  group(
    'the files seam fake',
    () => DraftFilesContract.run(FakeDraftFiles.new),
  );
}
