/// What goes around the composer's record button: a tap without a pointer,
/// and the press kept from the page.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

void main() {
  late FakeRecordSession session;
  late List<double> drags;

  ChatRecordController open(WidgetTester tester) {
    final start = tester.binding.clock.now();
    final desk = ChatRecordDesk(onTake: (ownerKey, take) async => true);
    session = FakeRecordSession(rules: desk.rules, sender: desk);
    final record = ChatRecordController(
      session: session,
      desk: desk,
      ownerKey: 'chat',
      policy: ChatRecordPolicy.android,
      confirm: (question) async => true,
      clock: () => tester.binding.clock.now().difference(start),
    );
    addTearDown(record.dispose);
    return record;
  }

  // A button as the composer draws one for a raw action, on a page that is
  // swiped sideways.
  Future<void> pump(
    WidgetTester tester,
    ChatRecordController? record, {
    TextDirection direction = TextDirection.ltr,
  }) {
    drags = [];
    return tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: Directionality(
          textDirection: direction,
          child: GestureDetector(
            onHorizontalDragUpdate: (details) => drags.add(details.delta.dx),
            child: Center(
              child: ChatRecordPressArea(
                controller: record,
                child: Semantics(
                  container: true,
                  button: true,
                  enabled: true,
                  label: 'Record',
                  excludeSemantics: true,
                  child: _Raw(onPointer: record?.onPointer),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('with no session there is the button and nothing more', (
    tester,
  ) async {
    await pump(tester, null);
    expect(find.byType(FocusableActionDetector), findsNothing);
    expect(
      find.descendant(
        of: find.byType(ChatRecordPressArea),
        matching: find.byType(RawGestureDetector),
      ),
      findsNothing,
    );
    await tester.drag(find.byType(_Raw), const Offset(-100, 0));
    expect(drags, isNotEmpty);
  });

  testWidgets('assistive technology taps the button by its label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, open(tester));
    final node = tester.getSemantics(find.bySemanticsLabel('Record'));
    expect(
      node,
      matchesSemantics(
        label: 'Record',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pump();
    expect(session.phase.value, isA<RecordPhase$RecordingLocked>());
    semantics.dispose();
  });

  testWidgets('the keyboard activates it once a press', (tester) async {
    await pump(tester, open(tester));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(session.phase.value, isA<RecordPhase$RecordingLocked>());
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(session.phase.value, isA<RecordPhase$RecordingLocked>());
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  testWidgets('a slide from the button never moves the page', (tester) async {
    final record = open(tester);
    await pump(tester, record);
    final press = await tester.startGesture(
      tester.getCenter(find.byType(_Raw)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(session.phase.value, isA<RecordPhase$RecordingHeld>());
    for (var step = 0; step < 6; step++) {
      await press.moveBy(const Offset(-10, 0));
    }
    expect(drags, isEmpty);
    expect(record.value.progress.cancel, greaterThan(0));
    await press.up();
  });

  testWidgets('from right to left it cancels to the right', (tester) async {
    final record = open(tester);
    await pump(tester, record, direction: TextDirection.rtl);
    expect(record.isMirrored, isTrue);
  });
}

class _Raw extends StatelessWidget {
  const _Raw({required this.onPointer});

  final ValueChanged<PointerEvent>? onPointer;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: onPointer,
    onPointerMove: onPointer,
    onPointerUp: onPointer,
    onPointerCancel: onPointer,
    child: const SizedBox.square(dimension: 48),
  );
}
