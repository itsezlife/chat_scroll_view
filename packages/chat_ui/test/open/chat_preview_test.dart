import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A chat shown as a preview: the scope's answer, the wait for the first
/// frame (`HeldOpenScope.ready` or 200 ms), the expand, the info hook; and
/// the read gate's table.
void main() {
  group('ChatPreviewScope', () {
    testWidgets('outside a preview a chat is not in preview', (tester) async {
      late bool previewing;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            previewing = ChatPreviewScope.previewingOf(context);
            return const SizedBox();
          },
        ),
      );
      expect(previewing, isFalse);
    });

    testWidgets('inside one it is, until expanded; the screen rebuilds', (
      tester,
    ) async {
      final preview = ChatPreviewController();
      addTearDown(preview.dispose);
      final seen = <bool>[];
      await tester.pumpWidget(
        ChatPreviewScope(
          controller: preview,
          child: Builder(
            builder: (context) {
              seen.add(ChatPreviewScope.previewingOf(context));
              return const SizedBox();
            },
          ),
        ),
      );
      preview.expand();
      await tester.pump();
      preview.expand();
      await tester.pump();
      expect(seen, [true, false]);
    });

    testWidgets('the chat\'s ready (a burst of them) opens it once', (
      tester,
    ) async {
      final preview = ChatPreviewController();
      addTearDown(preview.dispose);
      var opened = 0;
      preview.ready.then((_) => opened++).ignore();
      await tester.pumpWidget(
        ChatPreviewScope(
          controller: preview,
          child: Builder(
            builder: (context) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => HeldOpenScope.ready(context),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      expect(preview.isReady, isFalse);
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byType(GestureDetector));
      }
      await tester.pump();
      expect(preview.isReady, isTrue);
      expect(opened, 1);
    });

    testWidgets('a chat that never says ready opens after 200 ms', (
      tester,
    ) async {
      final preview = ChatPreviewController();
      addTearDown(preview.dispose);
      expect(HeldOpenPolicy.timeout, const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 199));
      expect(preview.isReady, isFalse);
      await tester.pump(const Duration(milliseconds: 1));
      expect(preview.isReady, isTrue);
    });
  });

  group('ChatReadGate', () {
    // App shown, route current, in preview → being read.
    const rows = [
      (true, true, false, true),
      (true, true, true, false),
      (true, false, false, false),
      (true, false, true, false),
      (false, true, false, false),
      (false, true, true, false),
      (false, false, false, false),
      (false, false, true, false),
    ];
    for (final (shown, current, previewing, read) in rows) {
      test('shown $shown, current $current, preview $previewing: '
          '${read ? '' : 'not '}being read', () {
        final preview = ValueNotifier(previewing);
        addTearDown(preview.dispose);
        final gate = ChatReadGate(
          appShown: shown,
          routeCurrent: current,
          previewing: preview,
        );
        addTearDown(gate.dispose);
        expect(gate.value, read);
        expect(
          ChatReadGate.rule(
            appShown: shown,
            routeCurrent: current,
            previewing: previewing,
          ),
          read,
        );
      });
    }

    test('opens by itself when the preview expands, notifying once', () {
      final preview = ChatPreviewController();
      addTearDown(preview.dispose);
      final gate = ChatReadGate(previewing: preview);
      addTearDown(gate.dispose);
      var heard = 0;
      gate.addListener(() => heard++);
      expect(gate.value, isFalse);
      preview.expand();
      expect(gate.value, isTrue);
      gate
        ..routeCurrent = true
        ..appShown = true;
      expect(heard, 1);
      gate.appShown = false;
      expect(gate.value, isFalse);
      expect(heard, 2);
    });

    testWidgets('a change while the frame builds notifies after it', (
      tester,
    ) async {
      final gate = ChatReadGate(routeCurrent: false);
      addTearDown(gate.dispose);
      var heard = 0;
      gate.addListener(() => heard++);
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            gate.routeCurrent = true;
            return const SizedBox();
          },
        ),
      );
      // Not inside the build: after the frame.
      expect(gate.value, isTrue);
      expect(heard, 1);
    });

    test('a gate without a preview follows the app and the route', () {
      final gate = ChatReadGate();
      addTearDown(gate.dispose);
      expect(gate.value, isTrue);
      gate.routeCurrent = false;
      expect(gate.value, isFalse);
      gate
        ..routeCurrent = true
        ..previewing = ValueNotifier(true);
      expect(gate.value, isFalse);
      gate.previewing = null;
      expect(gate.value, isTrue);
    });
  });
}
