/// The user's chat filters written to a server: the backend's RPCs and
/// their shapes, the demo log's own, and the local change settled by the
/// answer.
///
/// **Seam:** `BackendChatFilterWriter` over `FakeBackendServer`,
/// `DemoLogChatFilterWriter` over a `DemoUpdateLog`, and
/// `ChatFilterWriter.settling` over `ChatListLocalChanges`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_chat_filter_writer.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_session.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/demo_update_log.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/chat_filter_writer.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_backend_server.dart';

final _work = ChatFilter(
  id: const ChatFilterId(4),
  title: 'Work',
  kinds: ChatFilterKinds.groups | ChatFilterKinds.bots,
  excludeRead: true,
  always: const [CachedChatId('backend.1'), CachedChatId('design-review')],
  pinned: const [CachedChatId('backend.2')],
);

void main() {
  group('BackendChatFilterWriter', () {
    Future<(FakeBackendServer, BackendChatFilterWriter)> writerOver() async {
      final server = FakeBackendServer();
      await BackendSession(
        transport: server,
        store: FakeKeyValueStore(),
      ).userId();
      return (server, BackendChatFilterWriter(server));
    }

    test('a save sends the whole filter, a chat of another source passed '
        'over', () async {
      final (server, writer) = await writerOver();

      expect(await writer.write(ChatFilterWrite.save(_work)), isTrue);

      expect(server.calls.last.$1, 'save_chat_filter');
      expect(server.calls.last.$2['p_filter'], {
        'id': 4,
        'title': 'Work',
        'include_kinds': ['groups', 'bots'],
        'exclude_muted': false,
        'exclude_read': true,
        'exclude_archived': false,
        'always': [1],
        'never': <int>[],
        'pinned': [2],
      });
    });

    test('each write is its RPC', () async {
      final (server, writer) = await writerOver();
      const id = ChatFilterId(4);
      final rows = <(ChatFilterWrite, String, Map<String, Object?>)>[
        (const ChatFilterWrite.delete(id), 'delete_chat_filter', {'p_id': 4}),
        (
          const ChatFilterWrite.order([id, ChatFilterId(2)]),
          'reorder_chat_filters',
          {
            'p_ids': [4, 2],
          },
        ),
        (
          const ChatFilterWrite.pin(
            id,
            CachedChatId('backend.3'),
            pinned: true,
          ),
          'pin_in_filter',
          {'p_filter': 4, 'p_chat_id': 3, 'p_pinned': true},
        ),
        (
          const ChatFilterWrite.pinnedOrder(id, [
            CachedChatId('backend.3'),
            CachedChatId('backend.1'),
          ]),
          'reorder_filter_pinned',
          {
            'p_filter': 4,
            'p_chat_ids': [3, 1],
          },
        ),
      ];
      for (final (write, function, params) in rows) {
        await writer.write(write);
        expect(server.calls.last.$1, function, reason: '$write');
        expect(server.calls.last.$2, params, reason: '$write');
      }
    });

    test('a refusal, a server not reached and a pin of another source\'s '
        'chat are not applied', () async {
      final (server, writer) = await writerOver();
      server.refuse['delete_chat_filter'] = 'forbidden';
      expect(
        await writer.write(const ChatFilterWrite.delete(ChatFilterId(4))),
        isFalse,
      );
      server.reachable = false;
      expect(await writer.write(ChatFilterWrite.save(_work)), isFalse);
      server.reachable = true;
      expect(
        await writer.write(
          const ChatFilterWrite.pin(
            ChatFilterId(4),
            CachedChatId('design-review'),
            pinned: true,
          ),
        ),
        isFalse,
      );
    });
  });

  group('DemoLogChatFilterWriter', () {
    Future<DemoUpdateLog> logOver() async {
      final server = DemoChatServer(peerDelay: Duration.zero);
      final log = await DemoUpdateLog.load(
        server: server,
        chats: [
          DemoSyncChat(
            id: 'ada',
            title: 'Ada',
            shippedCount: 1,
            date: DateTime.utc(2026),
          ),
        ],
        user: 'Me',
        latency: Duration.zero,
      );
      addTearDown(() {
        log.dispose();
        server.dispose();
      });
      return log;
    }

    test('applies each write to the log; refused while cut', () async {
      final log = await logOver();
      var cut = false;
      final writer = DemoLogChatFilterWriter(
        log,
        cut: () => cut,
        latency: Duration.zero,
      );
      const id = ChatFilterId(4);

      await writer.write(
        ChatFilterWrite.save(ChatFilter(id: id, title: 'Four')),
      );
      await writer.write(
        const ChatFilterWrite.pin(id, CachedChatId('ada'), pinned: true),
      );
      expect(log.chatFilters.byId(id)?.pinned, [const CachedChatId('ada')]);
      await writer.write(const ChatFilterWrite.order([id]));
      expect(log.chatFilters.ids.last, id);

      cut = true;
      expect(await writer.write(const ChatFilterWrite.delete(id)), isFalse);
      expect(log.chatFilters.byId(id), isNotNull);
      cut = false;
      expect(await writer.write(const ChatFilterWrite.delete(id)), isTrue);
      expect(log.chatFilters.byId(id), isNull);
    });
  });

  test(
    'settling: an applied write settles applied, a refused one at once',
    () async {
      final local = ChatListLocalChanges()..applyFilters(ChatFilters.empty);
      final answers = <bool>[true, false];
      final write = ChatFilterWriter.settling(_Answering(answers), local);
      final shown = ChatFilters([_work]);

      local.putFilters(shown);
      write(ChatFilterWrite.save(_work));
      await pumpEventQueue();
      expect(
        local.pendingFilters,
        shown,
        reason: 'kept until the server agrees',
      );
      expect(local.applyFilters(shown), shown);
      expect(local.pendingFilters, isNull);

      local.putFilters(shown);
      write(ChatFilterWrite.save(_work));
      await pumpEventQueue();
      expect(local.pendingFilters, isNull);
    },
  );
}

final class _Answering implements ChatFilterWriter {
  _Answering(this.answers);

  final List<bool> answers;

  @override
  Future<bool> write(ChatFilterWrite write) async => answers.removeAt(0);
}
