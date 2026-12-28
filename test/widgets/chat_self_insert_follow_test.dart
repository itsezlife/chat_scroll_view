import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chat_message.dart';

// The user's own message is added while the list is scrolled up: the list goes
// to its end as the host's [ChatSelfInsertFollow] says, and tells on its way
// how far it still has to go.

const double _rowHeight = 60;
const Curve _curve = Cubic(0.199, 0.011, 0.279, 0.910);

IChatMessage _msg(int id, {String sender = 'peer'}) => ChatMessage$User(
  id: id,
  sender: sender,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: 'm$id',
);

class _Source extends ChatDataSource {
  _Source(this.count) {
    for (var i = 0; i < count; i++) {
      upsertMessage(_msg(i));
    }
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: count - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  final int count;

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const [];
}

void main() {
  late _Source source;
  late ChatScrollController scroll;

  Future<void> pump(
    WidgetTester tester, {
    ChatSelfInsertFollow follow = const ChatSelfInsertFollow.scaled(),
  }) async {
    source = _Source(200);
    scroll = ChatScrollController()..jumpTo(199);
    addTearDown(source.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 600,
            child: ChatScrollView(
              dataSource: source,
              controller: scroll,
              isSelfMessage: (message) => message.sender == 'me',
              selfInsertFollow: follow,
              messageBuilder: (context, id, message, status, runLayout) =>
                  SizedBox(
                    key: ValueKey('row $id'),
                    height: _rowHeight,
                    child: Text('$id'),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Rect rectOf(WidgetTester tester, int id) =>
      tester.getRect(find.byKey(ValueKey('row $id')));

  // Adds the user's own message and gives how long the list was on its way,
  // checking each frame where the row says it is.
  Future<int> send(WidgetTester tester, {required int id}) async {
    source.insertMessage(_msg(id, sender: 'me'));
    var arrived = -1;
    var last = double.infinity;
    for (var at = 0; at < 1600; at += 10) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.byKey(ValueKey('row $id')).evaluate().isEmpty) continue;
      final top = rectOf(tester, id).top;
      expect(top, lessThanOrEqualTo(last + 0.01));
      last = top;
      // Its place now, less what is left, is its place at the end.
      expect(top - scroll.travelLeft, closeTo(600 - _rowHeight, 0.5));
      if (scroll.travelLeft == 0 && arrived < 0) arrived = at;
    }
    expect(scroll.isAtTail.value, isTrue);
    return arrived;
  }

  const timed = ChatSelfInsertFollow(
    duration: Duration(milliseconds: 250),
    curve: _curve,
  );

  testWidgets('it takes its time from near', (tester) async {
    await pump(tester, follow: timed);
    scroll.scrollBy(100);
    await tester.pump();
    expect(await send(tester, id: 200), closeTo(260, 20));
  });

  testWidgets('it takes no longer from far', (tester) async {
    await pump(tester, follow: timed);
    scroll.jumpTo(20);
    await tester.pump();
    await tester.pump();
    expect(await send(tester, id: 200), closeTo(260, 30));
  });

  testWidgets('it may be there at once', (tester) async {
    await pump(tester, follow: const ChatSelfInsertFollow.jump());
    scroll.jumpTo(20);
    await tester.pump();
    await tester.pump();
    expect(await send(tester, id: 200), lessThan(20));
  });

  testWidgets('by default the farther the longer', (tester) async {
    await pump(tester);
    scroll.jumpTo(20);
    await tester.pump();
    await tester.pump();
    expect(await send(tester, id: 200), greaterThan(350));
  });

  testWidgets('one sent on the way has the list go on to it', (tester) async {
    await pump(tester, follow: timed);
    scroll.jumpTo(20);
    await tester.pump();
    await tester.pump();
    source.insertMessage(_msg(200, sender: 'me'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(await send(tester, id: 201), lessThan(300));
  });

  test('two follows of the same way are equal', () {
    expect(
      const ChatSelfInsertFollow.jump(),
      const ChatSelfInsertFollow(duration: Duration.zero),
    );
    expect(timed, isNot(const ChatSelfInsertFollow.scaled()));
  });
}
