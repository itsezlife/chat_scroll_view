/// The host's say over a long press on a message: a host that takes it (to
/// open the message menu, or to do nothing, where its platform's long press
/// is no selection) starts no span; one that declines it leaves the
/// viewport's selection span as it was.
///
/// **Seam:** [ChatScrollView.onMessageLongPress] over a loaded list under
/// the mobile selection policy, driven by real long presses, observed
/// through the requests the host got and the selection facade.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chat_message.dart';

IChatMessage _msg(int id) => ChatMessage$User(
  id: id,
  sender: 'User',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: 'content $id',
);

class _LoadedSource extends ChatDataSource {
  _LoadedSource(List<IChatMessage> messages) {
    upsertMessages(messages);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: messages.length - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

void main() {
  const count = 32;

  Future<ChatSelectionController> pump(
    WidgetTester tester, {
    required ChatMessageLongPressCallback? onMessageLongPress,
  }) async {
    final controller = ChatScrollController()..jumpTo(count - 1);
    final selection = ChatSelectionController(
      policy: const ChatSelectionPolicy.mobile(),
    );
    addTearDown(controller.dispose);
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 600,
              child: ChatScrollView(
                dataSource: _LoadedSource([
                  for (var i = 0; i < count; i++) _msg(i),
                ]),
                controller: controller,
                selectionController: selection,
                onMessageLongPress: onMessageLongPress,
                messageBuilder: (context, id, message, status, runLayout) =>
                    SizedBox(height: 60, child: Text('msg-$id')),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return selection;
  }

  testWidgets('a long press the host takes starts no selection; the host '
      "gets the pressed message's request", (tester) async {
    final requests = <ChatMessageMenuRequest>[];
    final selection = await pump(
      tester,
      onMessageLongPress: (request) {
        requests.add(request);
        return true;
      },
    );

    await tester.longPress(find.text('msg-${count - 1}'));
    await tester.pump();

    expect(requests.map((request) => request.messageId), [count - 1]);
    expect(requests.single.gesture, ChatMessageMenuGesture.longPress);
    expect(
      requests.single.slotGlobal.contains(requests.single.tapGlobal),
      isTrue,
    );
    expect(selection.isSelectionMode, isFalse);
    expect(selection.selectedIds, isEmpty);
  });

  testWidgets('a long press the host declines starts the selection as '
      'before', (tester) async {
    var asked = 0;
    final selection = await pump(
      tester,
      onMessageLongPress: (request) {
        asked++;
        return false;
      },
    );

    await tester.longPress(find.text('msg-${count - 1}'));
    await tester.pump();

    expect(asked, 1);
    expect(selection.selectedIds, {count - 1});
  });

  testWidgets('without a handler a long press starts the selection', (
    tester,
  ) async {
    final selection = await pump(tester, onMessageLongPress: null);

    await tester.longPress(find.text('msg-${count - 1}'));
    await tester.pump();

    expect(selection.selectedIds, {count - 1});
  });
}
