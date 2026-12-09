import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

void main() {
  group('ChatListDataSource contract', () {
    test('puts chats in order: pinned by rank, then newest first', () {
      final source = TestChatListDataSource()
        ..put([
          chat(1, ago: 30),
          chat(2, ago: 1),
          chat(3, ago: 60, pinned: 1),
          chat(4, ago: 90, pinned: 0),
        ]);
      expect(
        [for (final c in source.chats) c.chat],
        [chatId(4), chatId(3), chatId(2), chatId(1)],
      );
    });

    test('a draft newer than the top message dates the chat', () {
      final source = TestChatListDataSource()
        ..put([
          chat(1, ago: 5),
          chat(
            2,
            ago: 50,
            draft: ChatDraft(
              text: const RichText.plain('x'),
              date: minutesAgo(1),
            ),
          ),
        ]);
      expect(source.chats.first.chat, chatId(2));
    });

    test('an equal list does not notify; a change notifies once', () {
      final source = TestChatListDataSource();
      final heard = <List<ChatSummary>>[];
      source
        ..addChatsListener(heard.add)
        ..addChatsListener(heard.add)
        ..put([chat(1)])
        ..put([chat(1)])
        ..put([chat(1), chat(2)]);
      expect(heard, hasLength(2));
    });

    test('the folder view holds only its chats', () {
      final source = TestChatListDataSource()
        ..put([chat(1), chat(2, folder: ChatFolder.archive)]);
      expect(source.chatsIn(ChatFolder.archive).single.chat, chatId(2));
      expect(source.chatOf(chatId(1))?.chat, chatId(1));
    });

    test('load reads the device copy, then a page when it was empty', () async {
      final source = TestChatListDataSource(
        pages: [
          [chat(1)],
          [chat(2)],
        ],
      );
      final paging = <ChatListPaging>[];
      source.addPagingListener(paging.add);
      await Future.wait([source.load(), source.load()]);
      expect(source.loaded, isTrue);
      expect(source.pagesRead, 1);
      expect(source.hasMore, isTrue);
      expect(paging, const [ChatListPaging.loading(), ChatListPaging.idle()]);
    });

    test('loadMore: one at a time, dropped without more', () async {
      final source = TestChatListDataSource(
        cached: [chat(9)],
        pages: [
          [chat(1)],
        ],
      );
      await source.load();
      expect(source.pagesRead, 0);
      await Future.wait([source.loadMore(), source.loadMore()]);
      expect(source.pagesRead, 1);
      expect(source.hasMore, isFalse);
      await source.loadMore();
      expect(source.pagesRead, 1);
    });

    test('a failed page is paging\'s, and asking again retries', () async {
      final source = TestChatListDataSource(
        cached: [chat(9)],
        pages: [
          [chat(1)],
        ],
      );
      await source.load();
      source.failNext = StateError('down');
      await source.loadMore();
      expect(source.paging, isA<ChatListPaging$Failed>());
      await source.loadMore();
      expect(source.paging, const ChatListPaging.idle());
      expect(source.chats, hasLength(2));
    });

    test('after dispose it is silent', () {
      final source = TestChatListDataSource();
      final heard = <Object>[];
      source
        ..addChatsListener(heard.add)
        ..dispose()
        ..put([chat(1)]);
      expect(heard, isEmpty);
      expect(source.isDisposed, isTrue);
    });
  });

  group('SyncChatListDataSource', () {
    test('follows the headless list: device copy, then the engine', () async {
      final server = FakeSyncSource(date: chatListNow);
      final store = FakeSyncStore();
      await store.apply(
        SyncApplication(
          state: SyncState(pts: 0, date: chatListNow),
          chats: [chat(1, ago: 10)],
        ),
      );
      final engine = SyncEngine(source: server, store: store);
      final list = ChatList(engine: engine, store: store, source: server);
      final source = SyncChatListDataSource(list);
      addTearDown(() {
        source.dispose();
        list.dispose();
        engine.dispose();
      });
      await source.load();
      expect(source.chats.single.chat, chatId(1));
    });
  });
}
