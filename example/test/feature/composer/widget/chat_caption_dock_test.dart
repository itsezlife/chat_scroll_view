/// The attach caption's dock: the chat's keyboard-replacement stack under
/// the caption, frame by frame.
///
/// **Seam:** [ChatCaptionDock] over the app's test dependencies and a fake
/// soft keyboard, in a host laid out as the sheet lays its bar: the caption
/// island padded by [ChatCaptionDock.fieldBottomPad] on the dock's place,
/// at the screen's bottom.
library;

import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_caption_dock.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_shell/panel_shell.dart';

import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_dependencies.dart';

const double _safe = 34;
const double _keyboardHeight = 300;

/// Stands in for a viewer over the sheet: while it is up the dock is
/// paused, and it unpauses the dock as it is disposed, as the viewer's
/// caption dock does when its route goes.
class _Viewer extends StatefulWidget {
  const _Viewer({required this.dock});

  final ChatCaptionDock dock;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  @override
  void initState() {
    super.initState();
    widget.dock.paused = true;
  }

  @override
  void dispose() {
    widget.dock.paused = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

final class _Rig {
  _Rig(this.tester, this.dependencies, this.keyboard, this.caption, this.dock);

  final WidgetTester tester;
  final Dependencies dependencies;
  final FakeSoftKeyboard keyboard;
  final ComposerController caption;
  final ChatCaptionDock dock;

  static Future<_Rig> pump(WidgetTester tester) async {
    // The device's plugins answer nothing here.
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in ['dev.mpx.device_signals']) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    final dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    tester.view
      ..physicalSize = const Size(400, 800) * 3
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(bottom: _safe * 3)
      ..viewPadding = const FakeViewPadding(bottom: _safe * 3);
    addTearDown(tester.view.reset);
    final keyboard = FakeSoftKeyboard();
    addTearDown(keyboard.dispose);
    final caption = ComposerController();
    addTearDown(caption.dispose);
    final dock = ChatCaptionDock(
      emoji: dependencies.panel.emoji,
      recents: dependencies.panel.recents,
      keyboardHeights: dependencies.panel.keyboardHeights,
      view: tester.view,
      caption: caption,
      keyboard: keyboard,
    );
    addTearDown(dock.dispose);
    final viewer = ValueNotifier<bool>(false);
    addTearDown(viewer.dispose);
    _viewer = viewer;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Builder(
          builder: (context) => Stack(
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: viewer,
                builder: (context, up, _) =>
                    up ? _Viewer(dock: dock) : const SizedBox.shrink(),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ValueListenableBuilder<double>(
                      valueListenable: dock.fieldBottomPad,
                      builder: (context, pad, _) => Padding(
                        padding: EdgeInsets.only(bottom: pad),
                        child: Focus(
                          focusNode: caption.focusNode,
                          child: const SizedBox(
                            key: ValueKey('island'),
                            height: 48,
                          ),
                        ),
                      ),
                    ),
                    dock.buildPlace(context),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    return _Rig(tester, dependencies, keyboard, caption, dock);
  }

  static late ValueNotifier<bool> _viewer;

  /// Puts a viewer over the sheet (pausing the dock) or takes it away
  /// (unpausing it from the viewer's dispose).
  set viewerUp(bool value) => _viewer.value = value;

  double get screen => tester.view.physicalSize.height / 3;

  /// How far the island's bottom stands over the screen's bottom.
  double get lift =>
      screen - tester.getRect(find.byKey(const ValueKey('island'))).bottom;

  /// Unmounts the host and lets the panel's glyph pages expire (a minute
  /// after their catalogue goes).
  Future<void> finish() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// The keyboard up for the caption, at rest.
  Future<void> keyboardUp() async {
    caption.requestFocus();
    await tester.pump();
    keyboard.rest(_keyboardHeight);
    await tester.pumpAndSettle();
  }

  /// The keyboard moving from [from] to [to] over [steps] frames, each
  /// frame checked by [check].
  Future<void> keyboardMoves(
    double from,
    double to, {
    required int steps,
    required void Function(double height) check,
  }) async {
    for (var i = 1; i <= steps; i++) {
      final height = from + (to - from) * i / steps;
      keyboard.move(height, animating: i < steps);
      await tester.pump(const Duration(milliseconds: 16));
      check(height);
    }
    keyboard.stopMoving();
  }
}

void main() {
  testWidgets("the caption's panel is the chat's emoji page alone, on the "
      "chat's panel surface: rounded top corners and the glass", (
    tester,
  ) async {
    final rig = await _Rig.pump(tester);
    await rig.keyboardUp();
    rig.dock.togglePanel();
    await tester.pumpAndSettle();

    expect(rig.dock.panelUp, isTrue);
    final shell = tester.widget<PanelShell>(find.byType(PanelShell));
    expect(shell.controller.pages.map((page) => page.id), [EmojiPanelPage.id]);
    final surface = find.ancestor(
      of: find.byType(PanelShell),
      matching: find.byType(GlassSurface),
    );
    expect(surface, findsOneWidget);
    final glass = tester.widget<GlassSurface>(surface);
    expect(
      glass.material,
      GlassMaterial.panel,
      reason: "the chat's panel role",
    );
    final radius = glass.borderRadius!;
    expect(radius.topLeft.x, greaterThan(0));
    expect(radius.bottomLeft.x, 0);
  });

  testWidgets('keyboard to panel: the panel takes the keyboard place at its '
      'height and the keyboard goes down under it; the island never moves', (
    tester,
  ) async {
    final rig = await _Rig.pump(tester);
    await rig.keyboardUp();
    final up = rig.lift;
    expect(up, closeTo(_keyboardHeight, 0.5));

    rig.dock.togglePanel();
    await tester.pump();
    await tester.pump();
    expect(rig.caption.softKeyboard.value, SoftKeyboardMode.suppressed);
    expect(rig.keyboard.hideCount, 1, reason: 'the keyboard is lowered');
    await rig.keyboardMoves(
      _keyboardHeight,
      0,
      steps: 12,
      check: (_) => expect(rig.lift, closeTo(up, 0.5)),
    );
    await tester.pumpAndSettle();
    expect(rig.lift, closeTo(up, 0.5));
    expect(rig.caption.focusNode.hasFocus, isTrue);
  });

  testWidgets('panel to keyboard: the place is held (emptied, as the chat '
      'holds it) until the keyboard has risen; the island never moves', (
    tester,
  ) async {
    final rig = await _Rig.pump(tester);
    await rig.keyboardUp();
    rig.dock.togglePanel();
    await tester.pump();
    await rig.keyboardMoves(_keyboardHeight, 0, steps: 4, check: (_) {});
    await tester.pumpAndSettle();
    final up = rig.lift;

    rig.dock.togglePanel();
    await tester.pump();
    expect(rig.caption.softKeyboard.value, SoftKeyboardMode.auto);
    await rig.keyboardMoves(
      0,
      _keyboardHeight,
      steps: 12,
      check: (height) {
        expect(rig.lift, closeTo(up, 0.5), reason: 'keyboard at $height');
      },
    );
    await tester.pumpAndSettle();
    expect(rig.lift, closeTo(up, 0.5));
    expect(rig.dock.panelUp, isFalse);
    await rig.finish();
  });

  testWidgets('back closes the panel: it slides fully down, past the safe '
      'area, while the island comes down to the safe area and no lower', (
    tester,
  ) async {
    final rig = await _Rig.pump(tester);
    rig.dock.togglePanel();
    await tester.pumpAndSettle();
    expect(rig.dock.panelUp, isTrue);
    final up = rig.lift;
    expect(up, greaterThan(_safe));

    expect(rig.dock.handleBack(), isTrue);
    var last = up;
    final places = <double>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = rig.lift;
      expect(now, lessThanOrEqualTo(last + 0.01), reason: 'down, frame $i');
      expect(now, greaterThanOrEqualTo(_safe - 0.5), reason: 'frame $i');
      places.add(rig.dock.presentation.occupancy.value.bottom);
      last = now;
    }
    expect(rig.lift, closeTo(_safe, 0.5));
    expect(rig.dock.panelUp, isFalse);
    expect(
      places.where((place) => place > 0 && place < _safe),
      isNotEmpty,
      reason: 'the panel goes on below the safe area, off the screen',
    );
    expect(rig.dock.handleBack(), isFalse, reason: 'the sheet is next');
    await rig.finish();
  });

  testWidgets('the keyboard closing: the island comes down with it to the '
      'safe area and never dips under it', (tester) async {
    final rig = await _Rig.pump(tester);
    await rig.keyboardUp();
    await rig.keyboardMoves(
      _keyboardHeight,
      0,
      steps: 20,
      check: (height) => expect(
        rig.lift,
        greaterThanOrEqualTo(_safe - 0.5),
        reason: 'keyboard at $height',
      ),
    );
    await tester.pumpAndSettle();
    expect(rig.lift, closeTo(_safe, 0.5));
  });

  testWidgets('keyboard up, a viewer opens, the keyboard goes down, the '
      'viewer closes: the bar is at its rest place on the first frame', (
    tester,
  ) async {
    final rig = await _Rig.pump(tester);
    await rig.keyboardUp();
    expect(rig.lift, closeTo(_keyboardHeight, 0.5));

    rig.viewerUp = true;
    await tester.pump();
    await rig.keyboardMoves(_keyboardHeight, 0, steps: 12, check: (_) {});
    await tester.pumpAndSettle();

    rig.viewerUp = false;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(rig.lift, closeTo(_safe, 0.5));
  });

  testWidgets('unpaused as a viewer is disposed, the dock reads the keyboard '
      'on a frame of its own, never while the tree is locked', (tester) async {
    final rig = await _Rig.pump(tester);
    rig.viewerUp = true;
    await tester.pump();
    // The keyboard rises for the viewer's caption: the paused dock does not
    // follow it up.
    rig.keyboard.rest(_keyboardHeight);
    await tester.pumpAndSettle();
    expect(rig.lift, closeTo(_safe, 0.5));

    rig.viewerUp = false;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(rig.lift, closeTo(_keyboardHeight, 0.5));
  });

  testWidgets('a pick types into the caption', (tester) async {
    final rig = await _Rig.pump(tester);
    rig.dock.togglePanel();
    await tester.pumpAndSettle();
    rig.dock.shell
        .hostFor(EmojiPanelPage.id)
        .pick(const ContentKey.unicode('😀'), kind: SemanticKind.unicodeEmoji);
    await tester.pump();
    expect(rig.caption.richText.plain, '😀');
  });

  testWidgets('search, back, back: the panel closes and the keyboard stays '
      'down; the caption the focus comes back to holds its keyboard until '
      'it is tapped', (tester) async {
    final rig = await _Rig.pump(tester);
    await rig.keyboardUp();
    rig.dock.togglePanel();
    await tester.pump();
    await rig.keyboardMoves(_keyboardHeight, 0, steps: 4, check: (_) {});
    await tester.pumpAndSettle();
    expect(rig.dock.panelUp, isTrue);

    // Search takes the focus and raises the keyboard for its field.
    rig.dock.shell.openSearch();
    await tester.pumpAndSettle();
    final search = find.descendant(
      of: find.byType(PanelShell),
      matching: find.byType(EditableText),
    );
    expect(search, findsOneWidget);
    await tester.tap(search);
    await tester.pump();
    expect(rig.caption.hasFocus, isFalse);
    rig.keyboard.rest(_keyboardHeight);
    await tester.pumpAndSettle();

    for (var back = 0; back < 4 && rig.dock.panelUp; back++) {
      expect(rig.dock.handleBack(), isTrue);
      await tester.pump();
      if (rig.keyboard.hideCount > 0) rig.keyboard.rest(0);
      await tester.pumpAndSettle();
    }
    expect(rig.dock.panelUp, isFalse);
    expect(
      !rig.caption.hasFocus ||
          rig.caption.softKeyboard.value == SoftKeyboardMode.suppressed,
      isTrue,
      reason: 'no keyboard comes up for the caption the focus came back to',
    );
    await rig.finish();
  });

  testWidgets('settled (a viewer opens) with the panel up and its search '
      'focused over a raised keyboard: search closes, the keyboard goes '
      'down, the panel stays up on its page; and stays so', (tester) async {
    final rig = await _Rig.pump(tester);
    await rig.keyboardUp();
    rig.dock.togglePanel();
    await tester.pump();
    await rig.keyboardMoves(_keyboardHeight, 0, steps: 4, check: (_) {});
    await tester.pumpAndSettle();
    final page = rig.dock.shell.selectedPageId.value;
    rig.dock.shell.openSearch();
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PanelShell),
        matching: find.byType(EditableText),
      ),
    );
    await tester.pump();
    rig.keyboard.rest(_keyboardHeight);
    await tester.pumpAndSettle();
    final hides = rig.keyboard.hideCount;

    rig.dock.settle();
    await tester.pump();
    expect(rig.dock.shell.search.value.isOpen, isFalse);
    expect(rig.keyboard.hideCount, hides + 1, reason: 'the keyboard goes');
    rig.keyboard.rest(0);
    await tester.pumpAndSettle();
    expect(rig.dock.panelUp, isTrue);
    expect(rig.dock.shell.selectedPageId.value, page);
    expect(
      !rig.caption.hasFocus ||
          rig.caption.softKeyboard.value == SoftKeyboardMode.suppressed,
      isTrue,
      reason: 'no keyboard for the caption under its panel',
    );

    // Settled again with nothing to settle: nothing changes.
    rig.dock.settle();
    await tester.pumpAndSettle();
    expect(rig.dock.panelUp, isTrue);
    expect(rig.keyboard.hideCount, hides + 1);
    await rig.finish();
  });
}
