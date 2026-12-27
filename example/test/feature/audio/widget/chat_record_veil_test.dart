/// The chat goes dark behind a round video being recorded: all of the screen,
/// under the composer's controls.
///
/// **Seam:** `ChatScreen` over the composed dependencies with a fake recorder
/// and a keyboard the test moves.
library;

import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_bottom_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import '../../../support/sound_screen_rig.dart';

const Size _screen = Size(384, 832);

final Finder _button = find
    .byKey(const ValueKey<String>(ChatComposerActions.primary))
    .last;

/// The glass of the composer's row.
final Finder _island = find
    .descendant(
      of: find.byType(ComposerView),
      matching: find.byType(GlassSurface),
    )
    .first;

/// The box in the colour that lies over the chat.
Finder _veil(WidgetTester tester) {
  final stage = find.byType(ChatRecordRound);
  final color = ChromeThemeScope.recordOf(tester.element(stage)).round.veil;
  return find.descendant(
    of: stage,
    matching: find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == color,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (name, bar, keyboard) in [
    ('over the system\'s bar', 48.0, 0.0),
    ('with the keyboard up', 0.0, 300.0),
  ]) {
    testWidgets('all of the screen is dark, $name, while it is held, locked '
        'and paused', (tester) async {
      tester.view
        ..physicalSize = _screen * 2
        ..devicePixelRatio = 2
        ..padding = FakeViewPadding(top: 48, bottom: bar * 2)
        ..viewPadding = FakeViewPadding(top: 48, bottom: bar * 2);
      addTearDown(tester.view.reset);
      final rig = await SoundScreenRig.pump(tester);
      final record = tester
          .widget<ChatRecordButton>(find.byType(ChatRecordButton).last)
          .skin
          .record;
      await tester.tap(_button);
      await rig.settle();
      expect(record.value.kind, RecordKind.round);
      if (keyboard > 0) {
        await tester.tap(find.byKey(const ValueKey<String>('text')));
        await rig.settle(4);
        rig.keyboard.rest(keyboard);
        await rig.settle();
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      void expectDark(String state) {
        expect(
          tester.getRect(_veil(tester)),
          Offset.zero & _screen,
          reason: state,
        );
        // The controls are over it: a press on the row reaches it.
        final hits = tester.hitTestOnBinding(tester.getCenter(_island)).path;
        expect(
          hits.map((entry) => entry.target),
          contains(tester.renderObject(find.byType(ChatBottomChrome))),
          reason: state,
        );
        // The picture is over the composer, not behind it.
        expect(
          tester.getRect(find.byKey(ChatRecordRound.pictureKey)).bottom,
          lessThan(tester.getRect(_button).top),
          reason: state,
        );
        // The buttons of the camera stand 9 over the row.
        if (record.value.panel == ChatRecordPanel.recording) {
          expect(
            tester.getRect(_island).top -
                tester.getRect(find.byKey(ChatRecordRound.switchKey)).bottom,
            9,
            reason: state,
          );
        }
      }

      final press = await tester.startGesture(tester.getCenter(_button));
      await rig.settle();
      expect(record.value.isRecording, isTrue);
      expectDark('held');
      // The row is measured from the island's side.
      final row = find.byType(ChatRecordRow);
      expect(tester.getRect(row).left, tester.getRect(_island).left);
      final parts = find.descendant(
        of: row,
        matching: find.byType(CustomPaint),
      );
      expect([
        for (final part in parts.evaluate())
          tester.getRect(find.byElementPredicate((it) => it == part)).left -
              tester.getRect(_island).left,
      ], contains(ChatRecordStyle.android.row.timeStart));
      rig.session.record(const Duration(seconds: 3));
      rig.session.lock();
      await rig.settle(4);
      await press.up();
      await rig.settle();
      expectDark('locked');
      record.tap(RecordButton.pause);
      await rig.settle();
      expect(record.value.panel, ChatRecordPanel.preview);
      expectDark('paused');
      record.tap(RecordButton.cancel);
      await rig.settle(40);
      expect(_veil(tester), findsNothing);
      await rig.leave();
    });
  }
}
