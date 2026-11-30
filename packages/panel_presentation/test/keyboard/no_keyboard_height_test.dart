/// The panel with no keyboard height known (a hardware keyboard, a keyboard
/// never raised, one that reads zero), on every OS family's policy: it takes
/// the height its kind falls back to, never the window, and the presentation
/// diagnostics name the kind and where its height came from.
library;

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_presentation/testing.dart';
import 'package:panel_shell/panel_shell.dart';
import 'package:panel_shell/testing.dart';

const _phone = PanelWindow(width: 440, height: 956);
const _desktop = PanelWindow(width: 1280, height: 800);
const _safe = 34.0;

/// The host's slot box: as tall as the occupancy, with the view in it.
class _Host extends StatefulWidget {
  const _Host({required this.controller});

  final PanelPresentationController controller;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  @override
  void initState() {
    super.initState();
    widget.controller.occupancy.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.controller.occupancy.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Expanded(child: SizedBox.expand()),
      SizedBox(
        height: widget.controller.occupancy.value.bottom,
        child: PanelPresentationView(controller: widget.controller),
      ),
    ],
  );
}

void main() {
  for (final family in PanelOsFamily.values) {
    for (final window in [_phone, _desktop]) {
      for (final (keyboard, sample) in [
        ('never read', null),
        ('read as zero', const ImeSample(height: 0, safeAreaBottom: _safe)),
      ]) {
        testWidgets('${family.name}, $window, keyboard $keyboard', (
          tester,
        ) async {
          final diagnostics = RecordingDiagnostics.install();
          final ime = FakeImeInput();
          if (sample != null) ime.report(sample);
          final windowValue = ValueNotifier(window);
          final heights = await KeyboardHeightStore.open(FakeKeyValueStore());
          final replacement = KeyboardReplacementStrategy(
            ime: ime,
            heights: heights,
            window: windowValue,
            tuning: KeyboardReplacementTuning(
              fallbackHeight: KeyboardFallbackHeight.forFamily(family),
            ),
          );
          final popup = FakePresentationStrategy(
            const AnchoredPopup(),
            autoSettle: true,
          );
          final dock = FakePresentationStrategy(
            const Docked(),
            autoSettle: true,
          );
          final shell = PanelShellController(
            pages: [FakePanelPage('emoji').page],
            preferences: FakePreferenceStore(),
          );
          final policy = PanelPresentationPolicy.forFamily(family);
          final controller = PanelPresentationController(
            shell: shell,
            policy: policy,
            strategies: [replacement, popup, dock],
            window: window,
          );

          await tester.pumpWidget(
            PanelShellTestScope(child: _Host(controller: controller)),
          );
          controller.show();
          await tester.pump();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          await tester.pump(const Duration(milliseconds: 600));
          await tester.pump();

          final kind = policy.resolve(window: window, dockPreferred: false);
          final shown = diagnostics.whereOp(PanelPresentationOp.kindChosen);
          expect(shown, hasLength(1));
          expect(shown.single.category, ChatEventCategory.presentation);
          expect(shown.single.fields, {
            'kind': kind.name,
            'chosenBy': 'policy',
            'windowClass': window.windowClass.name,
            'windowWidthPx': window.width.round(),
            'windowHeightPx': window.height.round(),
          });

          final heightEvents = diagnostics.whereOp(
            PanelPresentationOp.slotHeight,
          );
          switch (kind) {
            case KeyboardReplacement():
              final safe = sample?.safeAreaBottom ?? 0;
              final fallback = KeyboardFallbackHeight.forFamily(
                family,
              ).contentHeight(window, safeBottom: safe);
              expect(controller.occupancy.value.bottom, fallback + safe);
              expect(
                controller.occupancy.value.bottom,
                lessThan(window.height / 2),
              );
              expect(heightEvents.single.fields['source'], 'fallback');
            case AnchoredPopup():
              // Sized by the window, never by a keyboard.
              expect(
                policy.popupHeight(windowHeight: window.height),
                lessThan(window.height),
              );
              expect(heightEvents, isEmpty);
            case Docked():
              fail('a dock was not preferred');
          }

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 2));
          controller.dispose();
          shell.dispose();
          replacement.dispose();
          popup.dispose();
          dock.dispose();
          windowValue.dispose();
          ime.dispose();
        });
      }
    }
  }
}
