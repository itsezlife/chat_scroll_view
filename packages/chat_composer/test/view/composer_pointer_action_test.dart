/// An action that takes the raw pointer: what reaches the host's handler,
/// and when the composer ends a press on its own.
///
/// **Seam:** `ActionDescriptor.onPointer` through `ComposerView`.
library;

import 'dart:ui' show SemanticsAction, Tristate;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_capabilities/testing.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/composer_harness.dart';

const _id = 'voice';

final _voiceDenied = ChatCapabilities(
  sending: SendingCapabilities(
    media: SendableMedia(
      allowed: MediaKindSet.all.without(MediaKindSet.of({MediaKind.voice})),
      denials: const {MediaKind.voice: DenialReason.everyone()},
    ),
  ),
);

void main() {
  late ComposerController controller;
  late List<PointerEvent> events;

  setUp(() {
    controller = ComposerController();
    events = [];
  });
  tearDown(() => controller.dispose());

  ActionDescriptor raw({
    bool enabled = true,
    bool visible = true,
    bool primary = false,
    bool heldBySlowMode = false,
    bool showsPress = true,
    ActionWrap? wrap,
    CapabilityAction? capability,
    ValueChanged<PointerEvent>? onPointer,
  }) => ActionDescriptor(
    id: _id,
    icon: ChromeIconId.voice,
    semanticLabel: 'Record',
    enabled: enabled,
    visible: visible,
    primary: primary,
    heldBySlowMode: heldBySlowMode,
    showsPress: showsPress,
    wrap: wrap,
    capability: capability,
    onPointer: onPointer ?? events.add,
  );

  Future<void> show(
    WidgetTester tester, {
    List<ActionDescriptor>? actions,
    bool enabled = true,
    bool busy = false,
    ChatCapabilitiesSource? capabilities,
  }) => tester.pumpWidget(
    composerHarness(
      ComposerView(
        controller: controller,
        capabilities: capabilities,
        spec: ComposerSpec(
          actions: actions ?? [raw()],
          enabled: enabled,
          busy: busy,
        ),
      ),
    ),
  );

  final button = find.byKey(const ValueKey<String>(_id));
  List<Type> kinds() => [
    for (final event in events)
      switch (event) {
        PointerDownEvent() => PointerDownEvent,
        PointerMoveEvent() => PointerMoveEvent,
        PointerUpEvent() => PointerUpEvent,
        PointerCancelEvent() => PointerCancelEvent,
        _ => event.runtimeType,
      },
  ];

  group('a press', () {
    testWidgets('gives its down, every move wherever it goes, and one up', (
      tester,
    ) async {
      await show(tester);
      final gesture = await tester.startGesture(tester.getCenter(button));
      await gesture.moveBy(const Offset(-1, 0));
      await gesture.moveBy(const Offset(-200, 0));
      await gesture.moveBy(const Offset(0, -300));
      await gesture.up();

      expect(kinds(), [
        PointerDownEvent,
        PointerMoveEvent,
        PointerMoveEvent,
        PointerMoveEvent,
        PointerUpEvent,
      ]);
      expect(events.map((event) => event.pointer).toSet(), hasLength(1));
      final size = tester.getSize(button);
      expect(
        events.first.localPosition,
        size.center(Offset.zero),
        reason: 'in the button',
      );
      expect(
        events.last.localPosition,
        size.center(Offset.zero) + const Offset(-201, -300),
      );
    });

    testWidgets('ends in one cancel when the system takes the pointer', (
      tester,
    ) async {
      await show(tester);
      final gesture = await tester.startGesture(tester.getCenter(button));
      await gesture.cancel();
      expect(kinds(), [PointerDownEvent, PointerCancelEvent]);
    });

    testWidgets('is one at a time: a second finger gives nothing', (
      tester,
    ) async {
      await show(tester);
      final first = await tester.startGesture(tester.getCenter(button));
      final second = await tester.startGesture(tester.getCenter(button));
      await second.moveBy(const Offset(5, 0));
      await second.up();
      expect(kinds(), [PointerDownEvent]);
      await first.up();
      expect(kinds(), [PointerDownEvent, PointerUpEvent]);

      final third = await tester.startGesture(tester.getCenter(button));
      await third.up();
      expect(kinds().skip(2), [PointerDownEvent, PointerUpEvent]);
    });

    testWidgets('a burst of taps is a down and an up each', (tester) async {
      await show(tester);
      for (var i = 0; i < 20; i++) {
        await tester.tap(button);
      }
      expect(kinds(), [
        for (var i = 0; i < 20; i++) ...[PointerDownEvent, PointerUpEvent],
      ]);
    });

    testWidgets('outlives a rebuild that changes the button around it, and '
        'goes on to the newest handler', (tester) async {
      await show(tester);
      final gesture = await tester.startGesture(tester.getCenter(button));
      final later = <PointerEvent>[];
      await show(
        tester,
        actions: [
          raw(
            onPointer: later.add,
            // A wrapper puts the button elsewhere in the tree.
            wrap: (context, button) =>
                Padding(padding: const EdgeInsets.all(1), child: button),
          ),
        ],
      );
      await gesture.moveBy(const Offset(-40, 0));
      await gesture.up();
      expect(kinds(), [PointerDownEvent]);
      expect(later, [isA<PointerMoveEvent>(), isA<PointerUpEvent>()]);
    });
  });

  group('the composer ends the press with one cancel when the action', () {
    late TestGesture gesture;

    Future<void> press(WidgetTester tester) async {
      await show(tester);
      gesture = await tester.startGesture(tester.getCenter(button));
    }

    Future<void> endsOnce(WidgetTester tester) async {
      await tester.pump();
      expect(kinds(), [PointerDownEvent, PointerCancelEvent]);
      expect(events.last.pointer, events.first.pointer);
      await gesture.moveBy(const Offset(10, 0));
      await gesture.up();
      expect(kinds(), hasLength(2), reason: 'nothing after the cancel');
    }

    testWidgets('is disabled', (tester) async {
      await press(tester);
      await show(tester, actions: [raw(enabled: false)]);
      await endsOnce(tester);
    });

    testWidgets('is hidden', (tester) async {
      await press(tester);
      await show(tester, actions: [raw(visible: false)]);
      await endsOnce(tester);
    });

    testWidgets('leaves the spec', (tester) async {
      await press(tester);
      await show(tester, actions: const []);
      await endsOnce(tester);
    });

    testWidgets('takes a tap instead', (tester) async {
      await press(tester);
      var taps = 0;
      await show(
        tester,
        actions: [
          ActionDescriptor(
            id: _id,
            icon: ChromeIconId.send,
            semanticLabel: 'Send',
            onTap: () => taps++,
          ),
        ],
      );
      await endsOnce(tester);
      expect(taps, 0, reason: 'the lift of a press that was not a tap');
      await tester.tap(button);
      expect(taps, 1);
    });

    testWidgets('goes with its composer', (tester) async {
      await press(tester);
      await tester.pumpWidget(const SizedBox());
      await endsOnce(tester);
    });

    testWidgets('is ended by a handler that rebuilds the host at once', (
      tester,
    ) async {
      late StateSetter rebuild;
      var enabled = true;
      await tester.pumpWidget(
        composerHarness(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return ComposerView(
                controller: controller,
                spec: ComposerSpec(
                  actions: [
                    raw(
                      enabled: enabled,
                      onPointer: (event) {
                        events.add(event);
                        setState(() {});
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      gesture = await tester.startGesture(tester.getCenter(button));
      rebuild(() => enabled = false);
      await tester.pump();
      await endsOnce(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('nothing reaches the handler of an action that is', () {
    Future<void> pressAt(WidgetTester tester, Offset at) async {
      final gesture = await tester.startGesture(at);
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.up();
      await tester.pump();
      expect(events, isEmpty);
    }

    testWidgets('disabled, by itself or by the spec', (tester) async {
      await show(tester, actions: [raw(enabled: false)]);
      await pressAt(tester, tester.getCenter(button));
      await show(tester, enabled: false);
      await pressAt(tester, tester.getCenter(button));
    });

    testWidgets('hidden', (tester) async {
      await show(tester);
      final at = tester.getCenter(button);
      await show(tester, actions: [raw(visible: false)]);
      await pressAt(tester, at);
    });

    testWidgets('primary while the composer is busy', (tester) async {
      await show(tester, actions: [raw(primary: true)], busy: true);
      await pressAt(tester, tester.getCenter(button));
    });

    testWidgets('denied by the chat: the press reports the denial, as a '
        "tap action's does", (tester) async {
      final denials = <CapabilityAction>[];
      controller.dispose();
      controller = ComposerController(
        capabilityFeedback: CapabilityFeedback(
          denialText: (action, reason) => 'Not here',
          onDenied: (action, reason) => denials.add(action),
        ),
      );
      final source = FakeChatCapabilitiesSource(_voiceDenied);
      addTearDown(source.dispose);
      await show(
        tester,
        actions: [raw(capability: CapabilityAction.sendVoice)],
        capabilities: source,
      );
      await tester.pump();
      await tester.tap(button);
      expect(events, isEmpty);
      expect(denials, [CapabilityAction.sendVoice]);
      // The attempt's repeat guard runs out.
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('the press feedback', () {
    ChromeInk ink(WidgetTester tester) => tester.widget<ChromeInk>(
      find.descendant(of: button, matching: find.byType(ChromeInk)),
    );

    testWidgets("is the composer's own by default, and off when the host "
        'draws the press', (tester) async {
      await show(tester);
      expect(ink(tester).yieldsTap, isTrue);
      await show(tester, actions: [raw(showsPress: false)]);
      expect(ink(tester).yieldsTap, isFalse);
      expect(ink(tester).onTap, isNull);
      final gesture = await tester.startGesture(tester.getCenter(button));
      await gesture.up();
      expect(kinds(), [PointerDownEvent, PointerUpEvent]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
      'of a primary one bounces',
      (tester) async {
        await show(tester, actions: [raw(primary: true)]);
        double scale() => tester
            .widget<ScaleTransition>(
              find
                  .descendant(
                    of: button,
                    matching: find.byType(ScaleTransition),
                  )
                  .first,
            )
            .scale
            .value;
        final gesture = await tester.startGesture(tester.getCenter(button));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 150));
        expect(scale(), lessThan(1));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(scale(), 1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  });

  group('beside a pointer', () {
    testWidgets('a wrapper stands around the button and hears the same '
        'press', (tester) async {
      final around = <PointerEvent>[];
      await show(
        tester,
        actions: [
          raw(
            wrap: (context, button) => Listener(
              onPointerDown: around.add,
              onPointerUp: around.add,
              child: button,
            ),
          ),
        ],
      );
      await tester.tap(button);
      expect(kinds(), [PointerDownEvent, PointerUpEvent]);
      expect(around, hasLength(2));
    });

    testWidgets('a recognizer in the wrapper may claim the pointer; the '
        'action still hears all of it', (tester) async {
      await show(
        tester,
        actions: [
          raw(
            wrap: (context, button) => RawGestureDetector(
              gestures: {
                EagerGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      EagerGestureRecognizer
                    >(EagerGestureRecognizer.new, (_) {}),
              },
              child: button,
            ),
          ),
        ],
      );
      final gesture = await tester.startGesture(tester.getCenter(button));
      await gesture.moveBy(const Offset(-100, 0));
      await gesture.up();
      expect(kinds(), [PointerDownEvent, PointerMoveEvent, PointerUpEvent]);
    });

    testWidgets('it is announced as an enabled button with no tap, and is '
        'no stop for the keyboard', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester);
      final data = tester.getSemantics(button).getSemanticsData();
      expect(data.label, 'Record');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      semantics.dispose();
    });

    testWidgets(
      'the submit key does nothing to a primary one',
      (tester) async {
        await show(tester, actions: [raw(primary: true)]);
        await enterFieldText(tester, 'hello');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(events, isEmpty);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });
}
