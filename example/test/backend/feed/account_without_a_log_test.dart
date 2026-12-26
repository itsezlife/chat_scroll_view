/// An account on a server that pushes events and answers snapshots, and keeps
/// no update log: what the app shows live, after a return it missed events
/// before, after a restart, and what the return costs.
///
/// | Away meanwhile | After the return |
/// | --- | --- |
/// | messages, edits, deletes, reads | the chat list as the server has it, every chat of it |
/// | the same in the chat on the screen | its rows as the server has them, to its new end |
/// | other rights in a chat | the chat's, with no request of its own |
/// | taken out of a chat | its row gone, its rights the removed ones |
///
/// **Seam:** the app's `AccountSync` and `ChatHistory` over `SyncSource$Feed`
/// and `AccountFeed$Fake`; the chat in a real `ChatScrollView`.
library;

import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/feed_account_rig.dart';

void main() {
  late FakeSyncStore device;

  setUp(() => device = FakeSyncStore());

  // The live feed is down while [happen] does, then back.
  Future<void> away(
    WidgetTester tester,
    FeedServerRig server,
    void Function() happen,
  ) async {
    server.log.feedLost();
    happen();
    await FeedAppRig.settle(tester);
    server.log.feedBack();
    await FeedAppRig.settle(tester);
  }

  group('live', () {
    testWidgets('a message, an edit and a delete reach the row and the open '
        'chat', (tester) async {
      final server = await FeedServerRig.start();
      server.post(1, 'before');
      final app = await FeedAppRig.launch(tester, server, store: device);
      await app.open(tester, 1);
      expect(find.text('before'), findsOneWidget);

      server.post(1, 'now');
      await FeedAppRig.settle(tester);
      expect(app.topOf(1), 'now');
      expect(app.row(1)?.unreadCount, 2);
      expect(find.text('now'), findsOneWidget);

      server.server.editMessage(FeedServerRig.id(1), 1, body: 'edited');
      await FeedAppRig.settle(tester);
      expect(app.topOf(1), 'edited');
      expect(find.text('edited'), findsOneWidget);

      server.server.deleteMessages(FeedServerRig.id(1), [1]);
      await FeedAppRig.settle(tester);
      expect(app.topOf(1), 'before');
      expect(find.text('edited'), findsNothing);
    });

    testWidgets('the first message of an empty chat shows', (tester) async {
      final server = await FeedServerRig.start();
      final app = await FeedAppRig.launch(tester, server, store: device);
      final chat = await app.open(tester, 1);
      expect(chat.newestKnownId, isNull);

      server.post(1, 'first');
      await FeedAppRig.settle(tester);
      expect(find.text('first'), findsOneWidget);
    });

    testWidgets('other rights and a removal are here at once', (tester) async {
      final server = await FeedServerRig.start();
      final app = await FeedAppRig.launch(tester, server, store: device);

      server.server.changeRights(
        FeedServerRig.id(1),
        ChatServerRights.readOnly,
      );
      server.server.removeFromChat(FeedServerRig.id(2));
      await FeedAppRig.settle(tester);

      expect(app.rightsIn(1).writes, isFalse);
      expect(app.row(2), isNull);
      expect(app.rightsIn(2), const ChatRights.removed());
    });
  });

  group('back after events were missed', () {
    testWidgets('the chat list is the server\'s again', (tester) async {
      final server = await FeedServerRig.start();
      server
        ..post(0, 'first')
        ..post(1, 'deleted while away')
        ..post(2, 'read elsewhere');
      final app = await FeedAppRig.launch(tester, server, store: device);

      await away(tester, server, () {
        server
          ..post(0, 'missed')
          ..server.deleteMessages(FeedServerRig.id(1), [0])
          ..server.markReadByUser(FeedServerRig.id(2), 0);
      });

      expect(app.topOf(0), 'missed');
      expect(app.row(0)?.unreadCount, 2);
      expect(app.topOf(1), isNull);
      expect(app.row(2)?.unreadCount, 0);
      expect(app.sync.engine.value, SyncPhase.idle);
    });

    testWidgets('the chat on the screen shows what came, what was edited and '
        'what was deleted', (tester) async {
      final server = await FeedServerRig.start();
      for (var n = 0; n < 5; n++) {
        server.post(0, 'message $n');
      }
      final app = await FeedAppRig.launch(tester, server, store: device);
      final chat = await app.open(tester, 0);

      await away(tester, server, () {
        server
          ..post(0, 'missed')
          ..server.editMessage(FeedServerRig.id(0), 3, body: 'edited')
          ..server.deleteMessages(FeedServerRig.id(0), [2]);
      });

      expect(chat.newestKnownId, 5);
      expect(find.text('missed'), findsOneWidget);
      expect(find.text('edited'), findsOneWidget);
      expect(find.text('message 2'), findsNothing);
      expect(find.text('message 4'), findsOneWidget);
    });

    testWidgets('the chat on the screen reaches its new end when more came '
        'than the rows it had loaded could hold', (tester) async {
      final server = await FeedServerRig.start();
      server.post(0, 'before');
      final app = await FeedAppRig.launch(tester, server, store: device);
      final chat = await app.open(tester, 0);

      await away(tester, server, () {
        for (var n = 1; n <= 200; n++) {
          server.post(0, 'missed $n');
        }
      });

      expect(chat.newestKnownId, 200);
      expect(find.text('before'), findsOneWidget, reason: 'the place is kept');
      app.scroll.jumpTo(200);
      await FeedAppRig.settle(tester);
      expect(find.text('missed 200'), findsOneWidget);
    });

    testWidgets('other rights and a removal while away are seen', (
      tester,
    ) async {
      final server = await FeedServerRig.start();
      server
        ..post(1, 'silenced')
        ..post(2, 'left');
      final app = await FeedAppRig.launch(tester, server, store: device);
      await app.open(tester, 2);

      await away(tester, server, () {
        server.server
          ..changeRights(FeedServerRig.id(1), ChatServerRights.readOnly)
          ..removeFromChat(FeedServerRig.id(2));
      });

      expect(app.rightsIn(1).writes, isFalse);
      expect(app.row(2), isNull);
      expect(app.rightsIn(2), const ChatRights.removed());
      expect(await device.readChats(), hasLength(2));
    });

    testWidgets('a chat past the first page of the list is right too, or gone '
        'from it', (tester) async {
      final server = await FeedServerRig.start(chats: 200);
      final app = await FeedAppRig.launch(tester, server, store: device);
      await app.readWholeList(tester);
      expect(app.sync.chatList.value, hasLength(200));

      await away(tester, server, () {
        server.server
          ..changeRights(FeedServerRig.id(150), ChatServerRights.readOnly)
          ..removeFromChat(FeedServerRig.id(151));
      });

      expect(app.rightsIn(150).writes, isFalse);
      expect(app.row(151), isNull);
      expect(app.sync.chatList.value, hasLength(199));
    });

    testWidgets('a message that comes while the list is read again is kept', (
      tester,
    ) async {
      final server = await FeedServerRig.start();
      final app = await FeedAppRig.launch(tester, server, store: device);
      server.server.requests.latency = const Duration(milliseconds: 100);

      server.log.feedLost();
      server.post(0, 'missed');
      server.log.feedBack();
      for (var n = 0; n < 6; n++) {
        await tester.pump(const Duration(milliseconds: 40));
        server.post(1, 'during $n');
      }
      await FeedAppRig.settle(tester);

      expect(app.topOf(0), 'missed');
      expect(app.topOf(1), 'during 5');
      expect(app.row(1)?.unreadCount, 6);
      expect(app.sync.engine.value, SyncPhase.idle);
    });

    testWidgets('a return the server does not answer keeps what the device '
        'has, and the next one reads again', (tester) async {
      final server = await FeedServerRig.start();
      server.post(2, 'here');
      final app = await FeedAppRig.launch(tester, server, store: device);
      server.server.requests.refusals[ChatServerRequest.filters] = 'busy';

      await away(tester, server, () {
        server
          ..post(0, 'missed')
          ..server.removeFromChat(FeedServerRig.id(2));
      });
      expect(app.sync.engine.value, isA<SyncPhase$Failed>());
      expect(app.topOf(0), isNull);

      server.server.requests.refusals.clear();
      await tester.pump(const Duration(seconds: 2));
      await FeedAppRig.settle(tester);
      expect(app.topOf(0), 'missed');
      expect(app.row(2), isNull);
      expect(app.sync.engine.value, SyncPhase.idle);
    });
  });

  group('a restart', () {
    testWidgets('offline shows the chats and the messages the device has', (
      tester,
    ) async {
      final server = await FeedServerRig.start();
      server.post(1, 'kept');
      final first = await FeedAppRig.launch(tester, server, store: device);
      await first.open(tester, 1);
      await first.close(tester);
      server.reachable.value = false;

      final app = await FeedAppRig.launch(tester, server, store: device);
      expect(app.sync.chatList.value, hasLength(3));
      expect(app.topOf(1), 'kept');
      final chat = await app.open(tester, 1);
      expect(chat.openedFromCache, isTrue);
      expect(find.text('kept'), findsOneWidget);

      server.post(1, 'came offline');
      server.reachable.value = true;
      await FeedAppRig.settle(tester);
      expect(app.topOf(1), 'came offline');
      expect(find.text('came offline'), findsOneWidget);
    });

    testWidgets('lists the server\'s chats: what was removed between the runs '
        'is gone, what came is there', (tester) async {
      final server = await FeedServerRig.start();
      for (var n = 0; n < 4; n++) {
        server.post(1, 'before $n');
      }
      final first = await FeedAppRig.launch(tester, server, store: device);
      server.post(1, 'live');
      await FeedAppRig.settle(tester);
      await first.close(tester);
      server
        ..post(0, 'between the runs')
        ..server.removeFromChat(FeedServerRig.id(2));

      final app = await FeedAppRig.launch(tester, server, store: device);
      expect(app.topOf(0), 'between the runs');
      expect(app.row(2), isNull);
      server.post(1, 'after');
      await FeedAppRig.settle(tester);
      expect(app.topOf(1), 'after');
      expect(app.row(1)?.unreadCount, 6);
    });
  });

  group('what a return costs, with 200 chats and one open', () {
    Future<(FeedServerRig, FeedAppRig)> twoHundred(WidgetTester tester) async {
      final server = await FeedServerRig.start(chats: 200);
      for (var n = 0; n < 10; n++) {
        server.post(0, 'message $n');
      }
      final app = await FeedAppRig.launch(tester, server, store: device);
      await app.readWholeList(tester);
      await app.open(tester, 0);
      return (server, app);
    }

    testWidgets('the requests of one return', (tester) async {
      final (server, _) = await twoHundred(tester);
      final before = server.server.requests.askedByKind;

      await away(tester, server, () => server.post(0, 'missed'));

      expect(find.text('missed'), findsOneWidget);
      expect(
        {
          for (final MapEntry(key: kind, value: count)
              in server.server.requests.askedByKind.entries)
            if (count - (before[kind] ?? 0) case final asked when asked > 0)
              kind: asked,
        },
        {
          // The first hundred chats, and the other hundred by id.
          ChatServerRequest.chatList: 1,
          ChatServerRequest.chatsById: 1,
          ChatServerRequest.filters: 1,
          // The open chat: its end, and the rows it has loaded.
          ChatServerRequest.historyEnds: 1,
          ChatServerRequest.history: 1,
        },
      );
    });

    testWidgets('a foreground the feed lived through costs none', (
      tester,
    ) async {
      final (server, app) = await twoHundred(tester);
      final asked = server.server.requests.asked;

      app.sync.engine.foregroundChanged(foreground: false);
      await tester.pump(const Duration(seconds: 6));
      server.post(0, 'in the background');
      app.sync.engine.foregroundChanged(foreground: true);
      await FeedAppRig.settle(tester);

      expect(app.topOf(0), 'in the background');
      expect(find.text('in the background'), findsOneWidget);
      expect(server.server.requests.asked - asked, 0);
    });
  });

  group('an answer of the history that is on its way', () {
    testWidgets('does not take away a message that came after it was made', (
      tester,
    ) async {
      final server = await FeedServerRig.start();
      server.post(0, 'before');
      final app = await FeedAppRig.launch(tester, server, store: device);
      final slow = _SlowAnswers(server.history);
      await app.open(tester, 0, remote: slow);

      slow.hold = Completer<void>();
      await away(tester, server, () => server.post(0, 'missed'));
      server.post(0, 'live');
      await FeedAppRig.settle(tester);
      slow.hold!.complete();
      slow.hold = null;
      await FeedAppRig.settle(tester);

      expect(find.text('missed'), findsOneWidget);
      expect(find.text('live'), findsOneWidget);
    });
  });
}

/// The server's messages, whose spans arrive once [hold] is done: read when
/// asked, as an answer on a slow line is.
final class _SlowAnswers implements ChatHistoryRemote {
  _SlowAnswers(this._server);

  final ChatHistoryRemote _server;
  Completer<void>? hold;

  @override
  Future<ChatHistorySpan> span(
    CachedChatId chat, {
    required int fromId,
    required int toId,
    bool scan = false,
  }) async {
    final span = await _server.span(chat, fromId: fromId, toId: toId);
    await hold?.future;
    return span;
  }

  @override
  IChatMessage rowOf(CachedMessage row) => _server.rowOf(row);

  @override
  Future<ChatHistoryEnds> ends(CachedChatId chat) => _server.ends(chat);

  @override
  bool get keepsReadMarks => _server.keepsReadMarks;

  @override
  Future<int?> readMark(CachedChatId chat) => _server.readMark(chat);

  @override
  MessageChangesSource? get changes => null;
}
