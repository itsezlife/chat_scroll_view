/// A page inside the message menu: a row opens it in the card's place, and a
/// back, the page's own way back or a swipe returns to the rows.
///
/// **Seam:** `ChatMessageMenu.show` with a `ChatMessageMenuItem.page`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart' show Reaction;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(ChatPreImeBackBinding.debugReset);

  late List<ChatMessageMenuResult?> results;
  setUp(() => results = []);

  Future<void> open(
    WidgetTester tester, {
    double pageHeight = 300,
    Offset tap = const Offset(300, 140),
    ChatMessageMenuPresentation presentation =
        ChatMessageMenuPresentation.sheet,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(
              await ChatMessageMenu.show(
                context: context,
                messageRect: Rect.fromLTWH(40, tap.dy - 20, 200, 48),
                tapGlobal: tap,
                presentation: presentation,
                reactions: const [Reaction.emoji('👍')],
                items: [
                  ChatMessageMenuItem.page(
                    row: (context, open) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: open,
                      child: const SizedBox(height: 48, child: Text('People')),
                    ),
                    page: (context, page) => SizedBox(
                      width: 260,
                      height: pageHeight,
                      child: Column(
                        children: [
                          TextButton(
                            onPressed: page.back,
                            child: const Text('Back'),
                          ),
                          TextButton(
                            onPressed: page.close,
                            child: const Text('Someone'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const ChatMessageMenuItem(
                    id: 'edit',
                    label: 'Edit',
                    icon: Icons.edit,
                  ),
                ],
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Finder card() => find.byType(ChatMessageMenuCard);

  testWidgets('a row opens its page in the card, which takes the page’s '
      'size; the strip goes, and comes back with the rows', (tester) async {
    await open(tester);
    final rows = tester.getSize(card());
    await tester.tap(find.text('People'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final middle = tester.getSize(card());
    expect(middle.height, inExclusiveRange(rows.height, 300));
    await tester.pumpAndSettle();
    expect(tester.getSize(card()), const Size(260, 300));
    expect(find.text('Edit').hitTestable(), findsNothing);
    expect(find.text('👍').hitTestable(), findsNothing);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Someone'), findsNothing);
    expect(tester.getSize(card()), rows);
    expect(find.text('👍').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(results, [const ChatMessageMenuResult.item('edit')]);
  });

  testWidgets('a system back and Escape step back to the rows first, then '
      'close the menu', (tester) async {
    for (final back in [
      () => tester.binding.handlePopRoute(),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
    ]) {
      results.clear();
      await open(tester);
      await tester.tap(find.text('People'));
      await tester.pumpAndSettle();
      await back();
      await tester.pumpAndSettle();
      expect(find.text('Someone'), findsNothing);
      expect(find.text('Edit').hitTestable(), findsOneWidget);
      expect(results, isEmpty);
      await back();
      await tester.pumpAndSettle();
      expect(results, [null]);
    }
  });

  testWidgets('a burst of presses on the row opens one page, and one while '
      'it turns does nothing', (tester) async {
    await open(tester);
    final row = tester.getCenter(find.text('People'));
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(row);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
    expect(find.text('Someone'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Someone'), findsNothing);
    expect(results, isEmpty);
  });

  testWidgets('a swipe to the end goes back; a short one does not', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('People'));
    await tester.pumpAndSettle();
    await tester.timedDrag(
      find.text('Someone'),
      const Offset(60, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(find.text('Someone').hitTestable(), findsOneWidget);
    await tester.timedDrag(
      find.text('Someone'),
      const Offset(200, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(find.text('Someone'), findsNothing);
    expect(results, isEmpty);
  });

  testWidgets('the page can close the menu', (tester) async {
    await open(tester);
    await tester.tap(find.text('People'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Someone'));
    await tester.pumpAndSettle();
    expect(results, [null]);
    expect(card(), findsNothing);
  });

  for (final presentation in ChatMessageMenuPresentation.values)
    testWidgets('a page taller than the room under a ${presentation.name} '
        'stays on the screen', (tester) async {
      await open(
        tester,
        tap: const Offset(300, 480),
        pageHeight: 400,
        presentation: presentation,
      );
      await tester.tap(find.text('People'));
      await tester.pumpAndSettle();
      final rect = tester.getRect(card());
      expect(rect.height, 400);
      expect(rect.bottom, lessThanOrEqualTo(600));
      expect(rect.top, greaterThanOrEqualTo(0));
    });
}
