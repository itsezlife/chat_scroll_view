/// What the app keeps of the edits, and what a start deletes.
///
/// **Seam:** [AttachEdits] over a fake key-value store and a real folder,
/// with the sent files given.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/attach_edits.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show RecipeAssetId;
import 'package:mpx_editor/mpx_editor.dart' as editor;

void main() {
  late Directory root;
  late FakeKeyValueStore storage;

  setUp(() {
    root = Directory.systemTemp.createTempSync('attach_edits_');
    storage = FakeKeyValueStore();
  });
  tearDown(() => root.deleteSync(recursive: true));

  // One run of the app over the same stores.
  AttachEdits run({Future<Set<EditFile>> Function()? sent}) => AttachEdits(
    storage: storage,
    directory: editor.EditFiles.directory(root.path),
    sent: sent ?? () async => const {},
  );

  Future<void> put(AttachEdits edits, String name) =>
      edits.files.directory.write(RecipeAssetId(name), Uint8List.fromList([1]));

  Set<String> names() => {
    for (final file in root.listSync()) file.uri.pathSegments.last,
  };

  AttachDraft draftOf(String file) => AttachDraft(
    items: [
      AttachItems.photo('p').copyWith(
        edits: ItemEdits(
          recipe: Uint8List.fromList([1]),
          files: [EditFile(file)],
        ),
      ),
    ],
  );

  Future<void> keep(AttachEdits edits, String chatKey, String file) async {
    await edits.openDraft(chatKey);
    await edits.drafts.write(chatKey, draftOf(file));
  }

  test('a start deletes what neither a draft of any chat nor anything sent '
      'names', () async {
    final before = run();
    for (final name in ['a.jpg', 'b.jpg', 'sent.jpg', 'left.jpg']) {
      await put(before, name);
    }
    await keep(before, 'chat.a', 'a.jpg');
    await keep(before, 'chat.b', 'b.jpg');

    await run(sent: () async => {EditFile('sent.jpg')}).sweep();

    expect(names(), {'a.jpg', 'b.jpg', 'sent.jpg'});
  });

  test('a chat opened many times at once is noted once', () async {
    final edits = run();
    await [
      for (var i = 0; i < 5; i++) edits.openDraft('chat.a'),
      edits.openDraft('chat.b'),
    ].wait;

    final kept = await storage.read(AttachEdits.namespace, 'chats');
    expect(kept?.value, '["chat.a","chat.b"]');
  });

  test('nothing is deleted when what was sent is not known', () async {
    final edits = run(sent: () async => throw const FormatException('job'));
    await put(edits, 'left.jpg');

    await edits.sweep();

    expect(names(), {'left.jpg'});
  });

  for (final (why, value) in [
    ('unreadable', const StoredValue('{}', version: 1)),
    ('of a later version', const StoredValue('["chat.a"]', version: 2)),
  ]) {
    test('nothing is deleted when the list of chats is $why', () async {
      final edits = run();
      await put(edits, 'a.jpg');
      await storage.write(AttachEdits.namespace, 'chats', value);

      await edits.sweep();

      expect(names(), {'a.jpg'});
    });
  }

  test('the editor remembers its tools across runs', () async {
    await run().memory.write('paint.tools', 'pen');

    expect(await run().memory.read('paint.tools'), 'pen');
    expect(await run().memory.read('video.step'), isNull);
  });
}
