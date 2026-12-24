/// One chat's draft over one open: written as the user picks, read whole or
/// in part, ended by a send or a cancel.
library;

import 'dart:typed_data';

import 'package:attach_model/attach_model.dart' as model;
import 'package:attach_model/attach_model.dart' hide EditFiles;
import 'package:attach_model/testing.dart' show AttachItems;
import 'package:attach_sheet/attach_sheet.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_editor/testing.dart';

void main() {
  late FakeEditFiles directory;
  late AttachEditFiles files;
  late FakeKeyValueStore storage;
  late AttachDraftStore store;
  late AttachSelection selection;

  AttachDraftStore reopened() => AttachDraftStore(storage, files: files.drafts);
  AttachDraftSession session() =>
      AttachDraftSession(store: store, files: files, chatKey: 'c1');

  setUp(() {
    directory = FakeEditFiles();
    files = AttachEditFiles(directory);
    storage = FakeKeyValueStore();
    store = reopened();
    selection = AttachSelection(
      policy: const AttachPolicy.android(),
      limits: const AttachLimits(),
    );
  });

  AttachItem edited(String id, {bool withFile = true}) {
    final name = RecipeAssetId('edit-$id.jpg');
    if (withFile) directory.files[name] = Uint8List(1);
    final recipe = EditRecipe(
      source: const RecipeSource(MediaDimensions(80, 60)),
    );
    final result = AttachEditResults.itemResultOf(
      EditResult(
        recipe: recipe,
        encoded: Uint8List.fromList(
          const EditRecipeBytesCodec().encode(recipe),
        ),
        settings: const ExportSettings(),
        stillFile: name,
      ),
    );
    return AttachItems.photo(
      id,
    ).copyWith(edits: result.edits, derived: result.derived);
  }

  test('what was picked and edited is there after the process ended', () async {
    session().follow(selection);
    selection
      ..toggle(edited('a'))
      ..toggle(AttachItems.photo('b'));
    await pumpEventQueue();

    store = reopened();
    final draft = await session().read();
    expect(draft!.items, selection.items);
    expect(draft.items.first.isEdited, isTrue);
  });

  test('items that are gone are left out; an edit whose file is gone leaves '
      'its item as it was picked', () async {
    await store.write(
      'c1',
      AttachDraft(
        items: [
          AttachItems.photo('gone'),
          edited('a'),
          edited('b', withFile: false),
        ],
      ),
    );
    final draft = await session().read(lost: (items) async => {items.first.id});
    expect(draft!.items.map((item) => (item.id.value, item.isEdited)), [
      ('a', true),
      ('b', false),
    ]);
  });

  test('a draft with nothing left is none', () async {
    await store.write('c1', AttachDraft(items: [AttachItems.photo('gone')]));
    expect(await session().read(lost: (items) async => {items.first.id}), null);
  });

  testWidgets('a caption is written when typing pauses', (tester) async {
    // Of this test's zone: its calls run after one another from here.
    store = reopened();
    final draft = session()..follow(selection);
    selection.toggle(AttachItems.photo('a'));
    await tester.pump();
    selection.caption = const RichText.plain('he');
    await tester.pump(const Duration(milliseconds: 500));
    selection.caption = const RichText.plain('hello');
    await tester.pump(const Duration(milliseconds: 500));
    expect((await store.read('c1'))!.caption, RichText.empty);
    await tester.pump(const Duration(milliseconds: 500));
    expect((await store.read('c1'))!.caption, const RichText.plain('hello'));
    await draft.discard();
  });

  test('a sent draft is gone and leaves the files that were sent', () async {
    final draft = session()..follow(selection);
    selection.toggle(edited('a'));
    await pumpEventQueue();
    files = AttachEditFiles(
      directory,
      sent: () async => {model.EditFile('edit-a.jpg')},
    );
    final sending = AttachDraftSession(
      store: store,
      files: files,
      chatKey: 'c1',
    );
    await sending.handOver();
    expect(await store.read('c1'), isNull);
    expect(directory.files, hasLength(1));
    await draft.discard();
  });

  test('a discarded draft is gone with its files, and a change after it '
      'writes nothing', () async {
    final draft = session()..follow(selection);
    selection.toggle(edited('a'));
    await pumpEventQueue();
    await draft.discard();
    selection.toggle(AttachItems.photo('b'));
    await pumpEventQueue();
    expect(await store.read('c1'), isNull);
    expect(directory.files, isEmpty);
  });

  test('a store that fails is told to diagnostics alone, and the next change '
      'is written', () async {
    final diagnostics = RecordingDiagnostics();
    final before = ChatDiagnostics.current;
    ChatDiagnostics.current = diagnostics;
    addTearDown(() => ChatDiagnostics.current = before);
    session().follow(selection);
    storage.failure = Exception('full');
    selection.toggle(AttachItems.photo('a'));
    await pumpEventQueue();
    expect(diagnostics.whereOp(AttachEditOp.draftNotKept), hasLength(1));
    storage.failure = null;
    selection.toggle(AttachItems.photo('b'));
    await pumpEventQueue();
    expect((await store.read('c1'))!.items, hasLength(2));
  });
}
