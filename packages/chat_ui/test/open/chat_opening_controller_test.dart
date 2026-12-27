import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ChatOpeningController opening;

  ChatOpeningController make({
    ChatOpeningPolicy policy = ChatOpeningPolicy.android,
    ChatKind kind = ChatKind.direct,
  }) {
    opening = ChatOpeningController(policy: policy, kind: kind);
    addTearDown(opening.dispose);
    return opening;
  }

  ChatOpeningForm form() => opening.formIn(ChromeWidthClass.compact);

  testWidgets('the form comes once the delay has passed, and again after a '
      'retry', (tester) async {
    make();
    expect(form(), ChatOpeningForm.none);
    await tester.pump(const Duration(milliseconds: 199));
    expect(form(), ChatOpeningForm.none);
    await tester.pump(const Duration(milliseconds: 1));
    expect(form(), ChatOpeningForm.spinner);

    opening.fail();
    expect(form(), ChatOpeningForm.failure);
    opening
      ..open()
      ..open();
    expect(form(), ChatOpeningForm.none);
    await tester.pump(HeldOpenPolicy.timeout);
    expect(form(), ChatOpeningForm.spinner);
    opening.land();
    expect(form(), ChatOpeningForm.none);
  });

  testWidgets('a chat that lands or fails within the delay shows no form for '
      'it', (tester) async {
    make().land();
    await tester.pump(const Duration(seconds: 1));
    expect(form(), ChatOpeningForm.none);
    make().fail();
    await tester.pump(const Duration(seconds: 1));
    expect(form(), ChatOpeningForm.failure);
  });

  testWidgets('a message sent takes the form\'s place at once, over a failure '
      'and its retry too', (tester) async {
    make();
    var heard = 0;
    opening.addListener(() => heard++);
    opening
      ..send()
      ..send();
    expect(heard, 1);
    expect(form(), ChatOpeningForm.sent);
    await tester.pump(HeldOpenPolicy.timeout);
    expect(form(), ChatOpeningForm.sent);
    opening.fail();
    expect(form(), ChatOpeningForm.failure);
    expect(opening.has(ChatOpeningPress.field), isFalse);
    expect(opening.has(ChatOpeningPress.back), isTrue);
    opening.open();
    expect(form(), ChatOpeningForm.sent);
    opening.land();
    expect(form(), ChatOpeningForm.none);
    heard = 0;
    opening.send();
    expect(heard, 0);
  });

  test('a listener added twice hears once, and nothing after dispose', () {
    make();
    var heard = 0;
    void listener() => heard++;
    opening
      ..addListener(listener)
      ..addListener(listener)
      ..fail();
    expect(heard, 1);
    opening
      ..dispose()
      ..open()
      ..send()
      ..land();
    expect(heard, 1);
  });

  group('the area', () {
    Future<void> show(
      WidgetTester tester, {
      ChatOpeningStyle style = ChatOpeningStyle.android,
      ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    }) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800)),
          child: ChromeThemeScope(
            palette: const ChromePalette.dark(),
            child: ChromeMotionScope(
              speed: speed,
              child: ChatOpeningArea(
                controller: opening,
                style: style,
                fill: const Color(0xFF202124),
                ink: const Color(0xFFFFFFFF),
                skeleton: (_) => const Text('shapes'),
                failure: (_) => const Text('failed'),
              ),
            ),
          ),
        ),
      ),
    );

    final spinner = find.byKey(ChatOpeningArea.spinnerKey);

    testWidgets('grows its spinner in, and out over the messages', (
      tester,
    ) async {
      make();
      await show(tester);
      expect(spinner, findsNothing);
      await tester.pump(HeldOpenPolicy.timeout);
      await tester.pump(const Duration(milliseconds: 75));
      double shown() => tester
          .widget<Opacity>(
            find.descendant(of: spinner, matching: find.byType(Opacity)),
          )
          .opacity;
      expect(shown(), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(shown(), 1);

      opening.land();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      expect(shown(), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(spinner, findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('fades the shapes of a group out, and shows a failure at '
        'once', (tester) async {
      make(kind: ChatKind.group);
      await show(tester);
      await tester.pump(HeldOpenPolicy.timeout);
      expect(find.byKey(ChatOpeningArea.skeletonKey), findsOneWidget);
      opening.fail();
      await tester.pump();
      expect(find.text('shapes'), findsNothing);
      expect(find.text('failed'), findsOneWidget);
      opening.open();
      await tester.pump();
      expect(find.text('failed'), findsNothing);
      await tester.pump(HeldOpenPolicy.timeout);
      opening.land();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('shapes'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump();
      expect(find.text('shapes'), findsNothing);
    });

    testWidgets('cuts under reduced motion', (tester) async {
      make();
      await show(tester, speed: ChromeMotionSpeed.instant);
      await tester.pump(HeldOpenPolicy.timeout);
      expect(spinner, findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      opening.land();
      await tester.pump();
      expect(spinner, findsNothing);
    });
  });
}
