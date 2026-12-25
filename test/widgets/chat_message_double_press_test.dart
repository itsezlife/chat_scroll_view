import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chat_message.dart';

const _count = 8;

final class _Source extends ChatDataSource {
  _Source() {
    upsertMessages([
      for (var id = 0; id < _count; id++)
        ChatMessage$User(
          id: id,
          sender: 'User',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          content: 'word$id other$id',
        ),
    ]);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: _count - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const [];
}

void main() {
  late List<int> single;
  late List<int> doubled;
  late int background;
  late int button;
  late bool possible;
  late ChatSelectionController selection;

  setUp(() {
    single = [];
    doubled = [];
    background = 0;
    button = 0;
    possible = true;
  });

  Future<void> show(
    WidgetTester tester, {
    ChatSelectionPolicy policy = const ChatSelectionPolicy.mobile(),
  }) async {
    selection = ChatSelectionController(policy: policy);
    for (var id = 0; id < _count; id++) {
      selection.putBody(id, Markdown.fromString('word$id other$id'));
    }
    final controller = ChatScrollController()..jumpTo(_count - 1);
    addTearDown(selection.dispose);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: ChatScrollView(
              dataSource: _Source(),
              controller: controller,
              selectionController: selection,
              onIdleMessageTap: switch (policy) {
                ChatSelectionPolicy$Desktop() => null,
                _ => (request) => single.add(request.messageId),
              },
              onBackgroundTap: () => background++,
              hasDoublePress: (id) => possible,
              onDoublePress: (press) => doubled.add(press.messageId),
              messageBuilder: (context, id, message, status, runLayout) =>
                  SizedBox(
                    height: 60,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 200,
                          child: ChatMarkdownBody(
                            messageId: id,
                            controller: selection,
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => button++,
                          child: SizedBox(
                            key: ValueKey('button-$id'),
                            width: 40,
                            height: 40,
                          ),
                        ),
                      ],
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Offset beside(WidgetTester tester, int id) =>
      tester.getCenter(find.byKey(ValueKey('button-$id'))) -
      const Offset(60, 0);

  Future<void> after(WidgetTester tester, int ms) =>
      tester.pump(Duration(milliseconds: ms));

  Future<void> twice(
    WidgetTester tester,
    Offset at, {
    Offset? second,
    int gap = 80,
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async {
    await tester.tapAt(at, kind: kind);
    await after(tester, gap);
    await tester.tapAt(second ?? at, kind: kind);
  }

  group('on touch', () {
    testWidgets('a single press opens 220 ms after it went down', (
      tester,
    ) async {
      await show(tester);
      await tester.tapAt(beside(tester, 5));
      await after(tester, 219);
      expect(single, isEmpty);
      await after(tester, 1);
      expect(single, [5]);
      expect(doubled, isEmpty);
    });

    testWidgets('a press held past the window opens as it lifts', (
      tester,
    ) async {
      await show(tester);
      final finger = await tester.startGesture(beside(tester, 5));
      await after(tester, 240);
      expect(single, isEmpty);
      await finger.up();
      expect(single, [5]);
    });

    testWidgets('where no double press is possible a single one opens at '
        'once', (tester) async {
      possible = false;
      await show(tester);
      await tester.tapAt(beside(tester, 5));
      expect(single, [5]);
      await tester.tapAt(beside(tester, 5));
      expect(single, [5, 5]);
      expect(doubled, isEmpty);
    });

    testWidgets('two presses are one double press and open nothing', (
      tester,
    ) async {
      await show(tester);
      await twice(tester, beside(tester, 5));
      expect(doubled, [5]);
      await after(tester, 500);
      expect(single, isEmpty);
    });

    testWidgets('it takes a press on plain text too', (tester) async {
      await show(tester);
      final text = tester.getTopLeft(find.byType(ChatMarkdownBody).at(5));
      await twice(tester, text + const Offset(10, 8));
      expect(doubled, hasLength(1));
      await after(tester, 500);
    });

    testWidgets('two presses too far apart in time are two single ones', (
      tester,
    ) async {
      await show(tester);
      await twice(tester, beside(tester, 5), gap: 230);
      await after(tester, 230);
      expect(single, [5, 5]);
      expect(doubled, isEmpty);
    });

    testWidgets('the time is from the first press going down, not from its '
        'lift', (tester) async {
      await show(tester);
      final finger = await tester.startGesture(beside(tester, 5));
      await after(tester, 150);
      await finger.up();
      await after(tester, 70);
      expect(single, [5]);
      await after(tester, 80);
      await tester.tapAt(beside(tester, 5));
      expect(doubled, isEmpty);
      await after(tester, 220);
      expect(single, [5, 5]);
    });

    testWidgets('presses on two messages are two single ones', (tester) async {
      await show(tester);
      await twice(tester, beside(tester, 5), second: beside(tester, 6));
      expect(single, [5]);
      await after(tester, 230);
      expect(single, [5, 6]);
      expect(doubled, isEmpty);
    });

    testWidgets('a press a widget in the row takes is neither', (tester) async {
      await show(tester);
      final at = tester.getCenter(find.byKey(const ValueKey('button-5')));
      await twice(tester, at);
      await after(tester, 500);
      expect(button, 2);
      expect(doubled, isEmpty);
      expect(single, isEmpty);
    });

    testWidgets('a burst of presses is a double press for each two', (
      tester,
    ) async {
      await show(tester);
      for (var i = 0; i < 6; i++) {
        await tester.tapAt(beside(tester, 5));
        await after(tester, 40);
      }
      expect(doubled, [5, 5, 5]);
      await after(tester, 500);
      expect(single, isEmpty);
    });

    testWidgets('while messages are selected each press toggles', (
      tester,
    ) async {
      await show(tester);
      selection.toggle(3);
      await tester.pump();
      await twice(tester, beside(tester, 5));
      expect(doubled, isEmpty);
      expect(selection.selectedIds, {3});
      await after(tester, 500);
      expect(single, isEmpty);
    });

    testWidgets('a waiting press goes with the chat', (tester) async {
      await show(tester);
      await tester.tapAt(beside(tester, 5));
      await tester.pumpWidget(const SizedBox());
      await after(tester, 500);
      expect(single, isEmpty);
    });
  });

  group('under a pointer', () {
    Future<void> showDesktop(WidgetTester tester) =>
        show(tester, policy: const ChatSelectionPolicy.desktop());

    testWidgets('a double click beside the text is one, and delays nothing', (
      tester,
    ) async {
      await showDesktop(tester);
      await tester.tapAt(beside(tester, 5), kind: PointerDeviceKind.mouse);
      expect(background, 1);
      await after(tester, 100);
      await tester.tapAt(beside(tester, 5), kind: PointerDeviceKind.mouse);
      expect(doubled, [5]);
      await after(tester, 500);
    });

    testWidgets('a double click over text selects the word', (tester) async {
      await showDesktop(tester);
      final text = tester.getTopLeft(find.byType(ChatMarkdownBody).at(5));
      await twice(
        tester,
        text + const Offset(10, 8),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(doubled, isEmpty);
      expect(selection.textSelectionPlainText(), startsWith('word'));
      expect(selection.textSelectionPlainText(), isNot(contains(' ')));
      await after(tester, 500);
    });

    testWidgets('two secondary clicks are none', (tester) async {
      await showDesktop(tester);
      for (var i = 0; i < 2; i++) {
        await tester.tapAt(
          beside(tester, 5),
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryButton,
        );
      }
      expect(doubled, isEmpty);
      await after(tester, 500);
    });
  });
}
