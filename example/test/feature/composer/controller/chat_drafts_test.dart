/// The composer's unsent text surviving a chat being left and opened again.
///
/// Drives the real [ComposerSession] over an in-memory [KeyValueStore]; leaving
/// a chat is the screen being replaced, opening it is a new rig over the same
/// storage.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_link_preview.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store_stored.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/input_harness.dart';
import '../../../support/test_composer.dart';

const _chat = ChatId('backend.1');

/// The draft debounce, with room to spare.
const _debounce = Duration(seconds: 1);

late FakeKeyValueStore _storage;
late TestComposer _services;

Future<InputRig> _open(
  WidgetTester tester, {
  ChatId chat = _chat,
  ChatDataSource? messages,
}) async {
  final rig = await InputRig.pump(
    tester,
    dependencies: _services,
    chatId: chat,
    messages: messages,
    // As a chat opens: its draft is read before its composer is made.
    drafts: ComposerDrafts(
      store: _services.drafts,
      saved: await _services.drafts.read(chat),
    ),
  );
  await tester.pump();
  return rig;
}

/// Leaves the chat: its screen goes away and the set with it.
Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

// The drafts' records: the boot writes others (the shipped packs' seed).
Map<String, StoredValue> _drafts() => {
  for (final MapEntry(:key, :value) in _storage.entries.entries)
    if (key.startsWith('${DraftStore$Stored.namespace}:')) key: value,
};

Future<ComposerDraft?> _stored() => DraftStore$Stored(_storage).read(_chat);

RichText get _loud =>
    RichText('make it loud', const [Entity(8, 4, EntityKind.bold)]);

void main() {
  setUp(() => _storage = FakeKeyValueStore());

  Future<void> boot(WidgetTester tester) async {
    _services = (await tester.runAsync(
      () => TestComposer.open(storage: _storage),
    ))!;
    addTearDown(_services.dispose);
  }

  group('drafts', () {
    testWidgets('typing, leaving and reopening restores the text with its '
        'entities', (tester) async {
      await boot(tester);
      var rig = await _open(tester);
      rig.set.composer.restore(_loud);
      await tester.pump();

      await _leave(tester);
      rig = await _open(tester);

      expect(rig.set.composer.richText, _loud);
      expect(rig.set.editing.value, isNull);
    });

    testWidgets('a link, a mention and a quote come back too', (tester) async {
      await boot(tester);
      var rig = await _open(tester);
      final draft = RichText('docs @Ann\nquoted', const [
        Entity(0, 4, EntityKind.link('https://flutter.dev')),
        Entity(5, 4, EntityKind.mention('7')),
        Entity(10, 6, EntityKind.quote),
      ]);
      rig.set.composer.restore(draft);
      await tester.pump();

      await _leave(tester);
      rig = await _open(tester);

      expect(rig.set.composer.richText, draft);
    });

    testWidgets('are written after the debounce, not on each change', (
      tester,
    ) async {
      await boot(tester);
      final rig = await _open(tester);
      final booted = _storage.writeCount;

      rig.set.composer.insertText('a');
      await tester.pump(const Duration(milliseconds: 100));
      rig.set.composer.insertText('b');
      await tester.pump(const Duration(milliseconds: 100));
      expect(_drafts(), isEmpty);

      await tester.pump(_debounce);
      expect(await _stored(), const ComposerDraft(markdown: 'ab'));
      expect(_storage.writeCount - booted, 1);
    });

    testWidgets('leaving at once still saves what was typed', (tester) async {
      await boot(tester);
      final rig = await _open(tester);

      rig.set.composer.insertText('typed last second');
      await _leave(tester);

      expect(
        await _stored(),
        const ComposerDraft(markdown: 'typed last second'),
      );
    });

    testWidgets('sending clears the stored key', (tester) async {
      await boot(tester);
      final rig = await _open(tester);
      rig.set.composer.insertText('hello');
      await tester.pump(_debounce);
      expect(await _stored(), isNotNull);

      await rig.tapAction(tester, ChatComposerActions.primary);
      await tester.pump();

      expect(rig.sent, ['hello']);
      expect(_drafts(), isEmpty);

      // The composer emptied by the send writes nothing back.
      await tester.pump(_debounce);
      expect(_drafts(), isEmpty);
    });

    testWidgets('an emptied composer leaves no draft', (tester) async {
      await boot(tester);
      final rig = await _open(tester);
      rig.set.composer.insertText('x');
      await tester.pump(_debounce);

      rig.set.composer.clear();
      await tester.pump(_debounce);

      expect(_drafts(), isEmpty);
    });

    testWidgets('an edit in progress restores into edit mode for the same '
        'message', (tester) async {
      await boot(tester);
      var rig = await _open(tester);
      rig.set.beginEdit(17, 'make it **loud**');
      rig.set.composer.insertText('!');
      await tester.pump();

      await _leave(tester);
      expect(
        await _stored(),
        const ComposerDraft(markdown: 'make it **loud**!', editing: 17),
      );
      rig = await _open(tester);

      expect(rig.set.editing.value?.id, 17);
      expect(rig.set.composer.text.text, 'make it loud!');
      expect(rig.set.composer.richText.entities, const [
        Entity(8, 4, EntityKind.bold),
      ]);

      await rig.tapAction(tester, ChatComposerActions.primary);
      await tester.pump();
      expect(rig.edited, ['17:make it **loud**!']);
      expect(_drafts(), isEmpty);
    });

    testWidgets('cancelling an edit does not leave the edit draft behind', (
      tester,
    ) async {
      await boot(tester);
      final rig = await _open(tester);
      rig.set.beginEdit(17, 'text');
      await tester.pump(_debounce);
      expect(
        await _stored(),
        const ComposerDraft(markdown: 'text', editing: 17),
      );

      rig.set.cancelEdit();
      await tester.pump(_debounce);

      expect(_drafts(), isEmpty);
    });

    testWidgets('the text typed before an edit comes back however the edit '
        'ends', (tester) async {
      await boot(tester);
      final messages = GeneratedChatDataSource(messageCount: 40);
      addTearDown(messages.dispose);
      final rig = await _open(tester, messages: messages);

      for (final (name, end) in <(String, Future<void> Function())>[
        ('cancelled', () async => rig.set.cancelEdit()),
        ('saved', rig.set.submit),
        ('saved with new media', () async => rig.set.endEdit(17)),
        ('its message deleted', () async => messages.removeMessages([17])),
      ]) {
        rig.set.composer.restore(_loud);
        rig.set.beginEdit(17, 'an old text');
        // Another message edited instead: still the same draft beneath.
        rig.set.beginEdit(16, 'another');
        rig.set.beginEdit(17, 'an old text');
        expect(rig.set.composer.richText.plain, 'an old text');
        await end();
        await tester.pump(_debounce);

        expect(rig.set.editing.value, isNull, reason: name);
        expect(rig.set.composer.richText, _loud, reason: name);
        expect((await _stored())?.editing, isNull, reason: name);
        expect((await _stored())?.markdown, 'make it **loud**', reason: name);
      }
    });

    testWidgets('an edit left and reopened keeps its item and the draft '
        'beneath it', (tester) async {
      await boot(tester);
      var rig = await _open(tester);
      rig.set.composer.restore(_loud);
      rig.set.beginEdit(17, 'a caption', item: const MediaItemId('second'));
      await tester.pump();

      await _leave(tester);
      rig = await _open(tester);
      expect(rig.set.editing.value?.id, 17);
      expect(rig.set.editing.value?.item, const MediaItemId('second'));
      expect(rig.set.composer.richText.plain, 'a caption');

      rig.set.cancelEdit();
      expect(rig.set.composer.richText, _loud);
    });

    testWidgets('the message being edited deleted ends the edit, empties the '
        'composer and leaves no edit draft', (tester) async {
      await boot(tester);
      final messages = GeneratedChatDataSource(messageCount: 40);
      addTearDown(messages.dispose);
      final rig = await _open(tester, messages: messages);
      rig.set.beginEdit(17, 'make it **loud**');
      await tester.pump(_debounce);

      messages.removeMessages([3]);
      await tester.pump();
      expect(rig.set.editing.value?.id, 17, reason: 'another message went');

      messages.removeMessages([17]);
      await tester.pump(_debounce);

      expect(rig.set.editing.value, isNull);
      expect(rig.set.composer.text.text, isEmpty);
      expect(_drafts(), isEmpty);
    });

    testWidgets('a restored draft is there from the first frame, and is not '
        'written back unchanged', (tester) async {
      await boot(tester);
      await DraftStore$Stored(
        _storage,
      ).write(_chat, const ComposerDraft(markdown: 'old'));
      final written = _storage.writeCount;

      final rig = await _open(tester);
      expect(rig.set.composer.text.text, 'old');
      await tester.pump(_debounce);

      expect(_storage.writeCount, written);
    });

    testWidgets('a store that fails does not break the composer', (
      tester,
    ) async {
      await boot(tester);
      final rig = await _open(tester);
      _storage.failure = Exception('disk full');

      rig.set.composer.insertText('still typing');
      await tester.pump(_debounce);
      await tester.pump();

      expect(rig.set.composer.text.text, 'still typing');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a draft is kept per chat', (tester) async {
      await boot(tester);
      final rig = await _open(tester);
      rig.set.composer.insertText('for chat one');
      await _leave(tester);

      final other = await _open(tester, chat: const ChatId('comments'));

      expect(other.set.composer.text.text, isEmpty);
    });

    testWidgets('the link preview options and dismissal come back', (
      tester,
    ) async {
      final diagnostics = RecordingDiagnostics.install();
      await boot(tester);
      var rig = await _open(tester);
      await rig.typeInField(tester, 'see https://a.b ');
      await tester.pump();
      rig.set.linkPreview
        ..setMedia(LinkPreviewMedia.large)
        ..invertMedia = true;
      await tester.pump(_debounce);
      final shown = (await _stored())!.linkPreview;
      expect(shown.options?.media, LinkPreviewMedia.large);
      expect(shown.invertMedia, isTrue);

      rig.set.linkPreview.dismiss();
      await _leave(tester);
      final stored = (await _stored())!.linkPreview;
      expect(stored.invertMedia, isTrue);
      expect(stored.dismissal?.isClear, isFalse);

      rig = await _open(tester);

      expect(rig.set.linkPreview.invertMedia, isTrue);
      expect(rig.set.linkPreview.dismissal.state, stored.dismissal);
      expect(rig.set.linkPreview.card.value, isNull);
      expect(diagnostics.whereOp(ChatLinkPreviewOp.draftRestored), [
        isChatEvent(fields: {'hadOptions': false, 'hadDismissal': true}),
      ]);
    });
  });
}
