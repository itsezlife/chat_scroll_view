/// What the app's stores read at start from the records earlier versions of
/// the app left on the device.
///
/// **Seam:** [AppStores.load] over a key-value store. Every namespace, key
/// and text here is a literal: they are what is on users' devices, so a
/// changed constant in the code must fail a test, not follow it.
library;

import 'dart:io';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatCenterBand, ChatSwipeAction;
import 'package:chat_scroll_view_example/src/common/l10n/app_language.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/feature/app/data/app_stores.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:content_model/content_model.dart' show StoredValue;
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;

void main() {
  late FakeKeyValueStore storage;

  setUp(() => storage = FakeKeyValueStore());

  Future<LoadedStores> load() {
    final teardowns = TeardownStack();
    addTearDown(teardowns.dispose);
    return AppStores.load(storage, teardowns);
  }

  Future<void> stored(
    String namespace,
    String key,
    String text, {
    int version = 1,
  }) => storage.write(namespace, key, StoredValue(text, version: version));

  group('a setting an earlier version stored', () {
    test('large emoji', () async {
      await stored('chat_settings', 'large_emoji', 'off');
      expect((await load()).messages.largeEmoji.value.value, isFalse);
      await stored('chat_settings', 'large_emoji', 'on');
      expect((await load()).messages.largeEmoji.value.value, isTrue);
    });

    test("large emoji's desktop cap", () async {
      await stored('chat_settings', 'large_emoji_desktop_limit', '7');
      expect((await load()).messages.largeEmojiDesktopLimit.value.value, 7);
    });

    test('message corners', () async {
      await stored('chat_settings', 'message_corners', '6');
      expect((await load()).messages.corners.value.value, 6);
    });

    test('swipe action', () async {
      for (final (text, action) in const [
        ('none', ChatSwipeAction.none),
        ('pin', ChatSwipeAction.pin),
        ('read', ChatSwipeAction.read),
        ('archive', ChatSwipeAction.archive),
        ('mute', ChatSwipeAction.mute),
        ('delete', ChatSwipeAction.delete),
        ('changeFolder', ChatSwipeAction.changeFolder),
      ]) {
        await stored('chat_list_settings', 'swipe_action', text);
        expect((await load()).chatList.swipeAction.value.value, action);
      }
    });

    test('language', () async {
      for (final (text, language) in const [
        ('russian', AppLanguage.russian),
        ('english', AppLanguage.english),
        ('system', AppLanguage.system),
        ('klingon', AppLanguage.system),
      ]) {
        await stored('app_settings', 'language', text);
        expect((await load()).language.value.value, language);
      }
    });

    test('archive hidden', () async {
      await stored('chat_list_settings', 'archive_hidden', 'hidden');
      expect((await load()).chatList.archiveHidden.value.value, isTrue);
      await stored('chat_list_settings', 'archive_hidden', 'pinned');
      expect((await load()).chatList.archiveHidden.value.value, isFalse);
    });

    test('the archive hints, each on its own', () async {
      await stored('chat_list_settings', 'archive_hint_shown', 'shown');
      final first = await load();
      expect(first.chatList.archiveHintShown.value.value, isTrue);
      expect(first.chatList.archiveHelpShown.value.value, isFalse);
      await stored('chat_list_settings', 'archive_help_shown', 'shown');
      expect((await load()).chatList.archiveHelpShown.value.value, isTrue);
    });

    test('last seen privacy', () async {
      await stored('presence_settings', 'last_seen_privacy', 'nobody');
      expect((await load()).lastSeen.value.value, LastSeenPrivacy.nobody);
      await stored('presence_settings', 'last_seen_privacy', 'everybody');
      expect((await load()).lastSeen.value.value, LastSeenPrivacy.everybody);
    });
  });

  group("a chat's record an earlier version stored", () {
    test('reading position', () async {
      await stored('chat_center_band', 'backend.1', '42:17.5');
      expect(
        await (await load()).centerBands.read(const ChatId('backend.1')),
        const ChatCenterBand(messageId: 42, offsetFromMessageTop: 17.5),
      );
    });

    test('reading position and draft of a chat kept under the old '
        'key', () async {
      await stored('chat_center_band', 'comments.ada', '7:-3.0');
      await stored('chat_draft', 'comments.ada', '\nhi');
      await stored('chat_center_band', 'comments', '8:0.0');

      final stores = await load();

      expect(
        await stores.centerBands.read(const ChatId('ada')),
        const ChatCenterBand(messageId: 7, offsetFromMessageTop: -3),
      );
      expect(
        await stores.drafts.read(const ChatId('ada')),
        const ComposerDraft(markdown: 'hi'),
      );
      expect(
        await stores.centerBands.read(const ChatId('chat')),
        const ChatCenterBand(messageId: 8, offsetFromMessageTop: 0),
      );
    });

    test('draft', () async {
      await stored(
        'chat_draft',
        'backend.1',
        '{"body":"half a *thought*","editing":9}',
        version: 2,
      );
      expect(
        await (await load()).drafts.read(const ChatId('backend.1')),
        const ComposerDraft(markdown: 'half a *thought*', editing: 9),
      );
    });

    test('local ids, under the hex of the chat id', () async {
      await stored(
        'demo_outbox.local_ids',
        '6164612031',
        '{"ids":[{"server":20,"local":21}]}',
      );
      expect(await LocalIdStore(storage).read(const ChatId('ada 1')), {20: 21});
    });

    test('a sent file, under the hex of its media key', () async {
      final folder = await Directory.systemTemp.createTemp('sent_files');
      addTearDown(() => folder.delete(recursive: true));
      final file = await File('${folder.path}/a.jpg').writeAsBytes([1]);
      // `remote-a`.
      const hex = '72656d6f74652d61';
      await stored('demo_outbox.sent_files', hex, file.path);
      expect(
        await SentFiles(storage).localContentOf(const MediaKey.remote('a')),
        isNotNull,
      );
      expect(
        await SentFiles(storage).localContentOf(const MediaKey.remote('b')),
        isNull,
      );
    });
  });
}
