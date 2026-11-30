/// What is under a panel takes a tap on the first frame after the panel's
/// hide has settled: nothing of the panel outlives its hide.
///
/// **Seams:** [PanelPresentationController.hide] for the keyboard
/// replacement (a host that gives the slot the occupancy's height under a
/// chat that counts its taps), the anchored popup (`PopupRig`) and the
/// docked section (`DockedRig`), settled when the
/// controller reads [PanelVisibility.hidden]; a tap where the panel stood
/// reaches the host's surface under it.
library;

import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_presentation/testing.dart';
import 'package:panel_shell/panel_shell.dart';
import 'package:panel_shell/testing.dart';

import '../docked/docked_rig.dart';
import '../popup/popup_rig.dart';

void main() {
  const frame = Duration(microseconds: 16667);

  /// Pumps frames until [controller] reads hidden, then one more.
  Future<void> settleHide(
    WidgetTester tester,
    PanelPresentationController controller,
  ) async {
    for (var frames = 0; frames < 120; frames++) {
      await tester.pump(frame);
      if (controller.state.value == PanelVisibility.hidden) {
        await tester.pump(frame);
        return;
      }
    }
    fail('the hide never settled');
  }

  bool hits(WidgetTester tester, Offset at, Finder target) {
    final box = tester.renderObject(target);
    return tester
        .hitTestOnBinding(at)
        .path
        .any((entry) => identical(entry.target, box));
  }

  testWidgets('the keyboard replacement', (tester) async {
    final ime = FakeImeInput();
    final window = ValueNotifier(const PanelWindow(width: 400, height: 600));
    final heights = await KeyboardHeightStore.open(FakeKeyValueStore());
    final keyboard = KeyboardReplacementStrategy(
      ime: ime,
      heights: heights,
      window: window,
    );
    final shell = PanelShellController(
      pages: [FakePanelPage('emoji').page],
      preferences: FakePreferenceStore(),
    );
    final controller = PanelPresentationController(
      shell: shell,
      policy: const PanelPresentationPolicy$Mobile(),
      strategies: [keyboard],
      window: window.value,
    );
    var taps = 0;
    await tester.pumpWidget(
      PanelShellTestScope(
        child: ValueListenableBuilder(
          valueListenable: controller.occupancy,
          builder: (context, occupancy, _) => Column(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                  child: const SizedBox.expand(),
                ),
              ),
              SizedBox(
                height: occupancy.bottom,
                child: PanelPresentationView(controller: controller),
              ),
            ],
          ),
        ),
      ),
    );
    controller.show();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    final panel = tester.getRect(find.byType(PanelShell)).center;

    controller.hide();
    await settleHide(tester, controller);
    await tester.tapAt(panel);
    expect(taps, 1, reason: 'the tap reached the chat where the panel stood');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    controller.dispose();
    shell.dispose();
    keyboard.dispose();
    window.dispose();
    ime.dispose();
  });

  testWidgets('the anchored popup', (tester) async {
    var taps = 0;
    final rig = PopupRig();
    await rig.pump(tester, onOutsideTap: () => taps++);
    rig.controller.show();
    await settleMotion(tester);
    final popup = tester.getRect(find.byType(PanelShell)).center;

    rig.controller.hide();
    await settleHide(tester, rig.controller);
    await tester.tapAt(popup);

    expect(taps, 1, reason: 'the tap reached the surface under the popup');
  });

  testWidgets('the docked section', (tester) async {
    final rig = DockedRig(dockPreferred: true);
    await rig.pump(tester);
    rig.controller.show();
    await settleDock(tester);
    final dock = tester.getRect(find.byType(PanelShell)).center;
    expect(hits(tester, dock, find.byKey(DockedRig.chatKey)), isFalse);

    rig.controller.hide();
    await settleHide(tester, rig.controller);

    expect(
      hits(tester, dock, find.byKey(DockedRig.chatKey)),
      isTrue,
      reason: 'the chat is under the tap where the section stood',
    );
  });
}
