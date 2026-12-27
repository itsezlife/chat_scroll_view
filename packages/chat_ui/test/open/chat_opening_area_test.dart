/// The forms that stand for a chat's messages: when each is drawn, how it
/// leaves, and what of it takes presses.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final spinner = find.byKey(ChatOpeningArea.spinnerKey);
  final skeleton = find.byKey(ChatOpeningArea.skeletonKey);

  ChatOpeningController controllerOf(ChatKind kind) {
    final controller = ChatOpeningController(
      policy: ChatOpeningPolicy.android,
      kind: kind,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  Future<void> pump(
    WidgetTester tester,
    ChatOpeningController controller, {
    Size window = const Size(400, 800),
    ChatOpeningStyle style = ChatOpeningStyle.android,
    VoidCallback? onUnder,
    VoidCallback? onFailure,
  }) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(size: window),
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(behavior: HitTestBehavior.opaque, onTap: onUnder),
            ChatOpeningArea(
              controller: controller,
              fill: const Color(0x66000000),
              ink: const Color(0xFFFFFFFF),
              style: style,
              semanticLabel: 'Loading',
              skeleton: (_) => const Text('rows'),
              sent: (_) => const Text('sent'),
              failure: (_) => GestureDetector(
                onTap: onFailure,
                child: const Text('failed'),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  testWidgets('goes with its page before anything was drawn', (tester) async {
    final controller = controllerOf(ChatKind.group);
    await pump(tester, controller);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing within the delay, then a spinner that shrinks away as '
      'the chat lands', (tester) async {
    final controller = controllerOf(ChatKind.direct);
    await pump(tester, controller);
    await tester.pump(const Duration(milliseconds: 199));
    expect(spinner, findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(spinner, findsOneWidget);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 150));

    controller.land();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(spinner, findsOneWidget);
    expect(find.bySemanticsLabel('Loading'), findsNothing);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump();
    expect(spinner, findsNothing);
  });

  testWidgets('a chat that lands within the delay never shows a form', (
    tester,
  ) async {
    final controller = controllerOf(ChatKind.direct);
    await pump(tester, controller);
    controller.land();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(spinner, findsNothing);
      expect(skeleton, findsNothing);
    }
  });

  testWidgets('a group has the shapes of messages, a spinner in a wide '
      'window; neither takes a press', (tester) async {
    final controller = controllerOf(ChatKind.group);
    var under = 0;
    await pump(tester, controller, onUnder: () => under++);
    await tester.pump(const Duration(milliseconds: 200));
    expect(skeleton, findsOneWidget);
    await tester.tapAt(const Offset(200, 400));
    expect(under, 1);

    await pump(tester, controller, window: const Size(1200, 900));
    expect(skeleton, findsNothing);
    expect(spinner, findsOneWidget);
  });

  testWidgets('a failure takes the place of the form at once and is pressed; '
      'reading again takes it away', (tester) async {
    final controller = controllerOf(ChatKind.group);
    var pressed = 0;
    await pump(tester, controller, onFailure: () => pressed++);
    await tester.pump(const Duration(milliseconds: 200));
    controller.fail();
    await tester.pump();
    expect(skeleton, findsNothing);
    await tester.tap(find.text('failed'));
    expect(pressed, 1);

    controller.open();
    await tester.pump();
    expect(find.text('failed'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(skeleton, findsOneWidget);
  });

  testWidgets('a message sent stands in the spinner\'s place, and is gone in '
      'the frame the chat lands', (tester) async {
    final controller = controllerOf(ChatKind.direct);
    await pump(tester, controller);
    await tester.pump(const Duration(milliseconds: 200));
    controller.send();
    await tester.pump();
    expect(spinner, findsNothing);
    expect(find.text('sent'), findsOneWidget);
    controller.land();
    await tester.pump();
    expect(find.text('sent'), findsNothing);
  });

  testWidgets("a browser's spinner is whole at once and cut", (tester) async {
    final controller = controllerOf(ChatKind.direct);
    await pump(tester, controller, style: ChatOpeningStyle.web);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
    expect(tester.getSize(find.byType(ChromeSpinner)), const Size(42, 42));
    controller.land();
    await tester.pump();
    expect(spinner, findsNothing);
  });
}
