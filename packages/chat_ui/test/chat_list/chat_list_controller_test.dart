import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

void main() {
  testWidgets('load reads the device copy first, in order, with no network', (
    tester,
  ) async {
    final rig = await ChatListRig.create(
      cached: [chat(1, ago: 9), chat(2, ago: 1), chat(3, ago: 5, pinned: 0)],
    );
    addTearDown(rig.dispose);
    final narrative = <String>[];
    rig.controller.addListener(
      () => narrative.add(rig.controller.state.toString()),
    );

    unawaited(rig.controller.load());
    await tester.pump();

    expect(rig.order, [chatId(3), chatId(2), chatId(1)]);
    expect(rig.source.chatPageRequests, isEmpty);
    expect(rig.controller.state, isA<ChatListState$Idle>());
    expect(rig.controller.state.data.loaded, isTrue);
    expect(
      narrative,
      containsAllInOrder([
        'ChatListState.processing{message: Reading the chat list kept on '
            'the device}',
        'ChatListState.idle{message: Chat list loaded: 3 chats}',
      ]),
    );
  });

  testWidgets('an empty device copy asks the first page', (tester) async {
    final rig = await ChatListRig.create(server: [chat(1), chat(2, ago: 3)]);
    addTearDown(rig.dispose);

    unawaited(rig.controller.load());
    await tester.pump();

    expect(rig.source.chatPageRequests, [null]);
    expect(rig.order, [chatId(1), chatId(2)]);
    expect(rig.controller.state.data.hasMore, isFalse);
  });

  testWidgets('loadMore pages until the end, dropping a second call', (
    tester,
  ) async {
    final rig = await ChatListRig.create(
      server: [for (var n = 1; n <= 5; n++) chat(n, ago: n)],
      pageSize: 2,
    );
    addTearDown(rig.dispose);
    unawaited(rig.controller.load());
    await tester.pump();
    expect(rig.order, hasLength(2));

    unawaited(rig.controller.loadMore());
    unawaited(rig.controller.loadMore());
    await tester.pump();
    expect(rig.order, hasLength(4));
    expect(rig.source.chatPageRequests, hasLength(2));

    unawaited(rig.controller.loadMore());
    await tester.pump();
    expect(rig.order, hasLength(5));
    expect(rig.controller.state.data.hasMore, isFalse);
    expect(rig.controller.state.canLoadMore, isFalse);

    unawaited(rig.controller.loadMore());
    await tester.pump();
    expect(rig.source.chatPageRequests, hasLength(3));
  });

  testWidgets('a failed page is failed, and asking again retries', (
    tester,
  ) async {
    final rig = await ChatListRig.create(
      server: [for (var n = 1; n <= 3; n++) chat(n, ago: n)],
      pageSize: 2,
    );
    addTearDown(rig.dispose);
    unawaited(rig.controller.load());
    await tester.pump();

    rig.source.unreachable = true;
    unawaited(rig.controller.loadMore());
    await tester.pump();
    expect(rig.controller.state, isA<ChatListState$Failed>());
    expect(rig.controller.state.message, 'Failed to load more chats');
    expect(rig.controller.state.error, isA<SyncUnreachable>());
    expect(rig.controller.state.canLoadMore, isTrue);

    rig.source.unreachable = false;
    unawaited(rig.controller.loadMore());
    await tester.pump();
    expect(rig.controller.state, isA<ChatListState$Idle>());
    expect(rig.order, hasLength(3));
  });

  testWidgets('a new message moves its chat to the top', (tester) async {
    final rig = await ChatListRig.create(
      server: [chat(1, ago: 9), chat(2, ago: 1)],
    );
    addTearDown(rig.dispose);
    unawaited(rig.controller.load());
    rig.engine.launched();
    await tester.pump();
    expect(rig.order, [chatId(2), chatId(1)]);

    rig.source.append([
      SyncUpdate.newMessage(chatId(1), message(20), preview: 'new'),
    ]);
    await tester.pump();

    expect(rig.order, [chatId(1), chatId(2)]);
    expect(rig.controller.state.data.chats.first.unreadCount, 1);
  });

  testWidgets(
    'the main folder holds the archive apart, and a folder switches',
    (tester) async {
      final rig = await ChatListRig.create(
        cached: [
          chat(1),
          chat(2, ago: 2, folder: ChatFolder.archive, unread: 2),
          chat(3, ago: 3, folder: ChatFolder.archive),
        ],
      );
      addTearDown(rig.dispose);
      unawaited(rig.controller.load());
      await tester.pump();

      expect(rig.order, [chatId(1)]);
      expect(rig.controller.state.data.archived, hasLength(2));
      expect(rig.controller.state.data.showsArchive, isTrue);

      rig.controller.showFolder(ChatFolder.archive);
      expect(rig.order, [chatId(2), chatId(3)]);
      expect(rig.controller.state.data.showsArchive, isFalse);
      expect(rig.controller.state.message, 'Showing folder 1');
    },
  );

  testWidgets('a change while a page runs keeps the phase', (tester) async {
    final rig = await ChatListRig.create(
      server: [for (var n = 1; n <= 4; n++) chat(n, ago: n)],
      pageSize: 2,
    );
    addTearDown(rig.dispose);
    unawaited(rig.controller.load());
    rig.engine.launched();
    await tester.pump();
    rig.source.gate.pause();
    unawaited(rig.controller.loadMore());
    await tester.pump();
    expect(rig.controller.state.isProcessing, isTrue);

    rig.source.append([
      SyncUpdate.draft(
        chatId(1),
        ChatDraft(text: const RichText.plain('x'), date: minutesAgo(0)),
      ),
    ]);
    await tester.pump();
    expect(rig.controller.state.isProcessing, isTrue);

    rig.source.gate.resume();
    await tester.pump();
    expect(rig.controller.state.isIdle, isTrue);
  });
}
