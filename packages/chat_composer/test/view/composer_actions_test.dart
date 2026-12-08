import 'dart:ui' show Tristate;

import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:composer_editable/composer_editable.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphnext/morphnext.dart';

import '../support/composer_harness.dart';

ActionDescriptor _action(
  String id, {
  ActionPlacement placement = ActionPlacement.trailing,
  bool enabled = true,
  bool visible = true,
  bool primary = false,
  ChromeIconId icon = ChromeIconId.attach,
  VoidCallback? onTap,
  ActionWrap? wrap,
  bool active = false,
}) => ActionDescriptor(
  id: id,
  icon: icon,
  semanticLabel: 'Label $id',
  placement: placement,
  enabled: enabled,
  visible: visible,
  primary: primary,
  onTap: onTap,
  wrap: wrap,
  active: active,
);

void main() {
  late ComposerController controller;

  setUp(() => controller = ComposerController());
  tearDown(() => controller.dispose());

  Future<void> show(
    WidgetTester tester,
    ComposerSpec spec, {
    TextDirection direction = TextDirection.ltr,
  }) => tester.pumpWidget(
    composerHarness(
      ComposerView(controller: controller, spec: spec),
      textDirection: direction,
    ),
  );

  Finder button(String id) => find.byKey(ValueKey<String>(id));

  group('hover', () {
    final tokens = ActionTokens.fromPalette(const ChromePalette.light());

    Color glyphOf(WidgetTester tester, String id) => tester
        .widget<AnimatedChromeIcon>(
          find.descendant(
            of: button(id),
            matching: find.byType(AnimatedChromeIcon),
          ),
        )
        .color!;

    Future<TestGesture> mouse(WidgetTester tester) async {
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: const Offset(1, 1));
      addTearDown(gesture.removePointer);
      return gesture;
    }

    testWidgets('a mouse over an action turns its glyph to the hover colour, '
        'and off it turns it back', (tester) async {
      await show(
        tester,
        ComposerSpec(
          actions: [
            _action('a', onTap: () {}),
            _action('b', onTap: () {}),
          ],
        ),
      );
      final idle = glyphOf(tester, 'a');
      expect(idle, tokens.icon);
      final pointer = await mouse(tester);

      await pointer.moveTo(tester.getCenter(button('a')));
      await tester.pump();
      expect(glyphOf(tester, 'a'), tokens.iconHover);
      expect(glyphOf(tester, 'b'), idle, reason: 'only the one it is over');

      await pointer.moveTo(const Offset(1, 1));
      await tester.pump();
      expect(glyphOf(tester, 'a'), idle);
    });

    testWidgets('a disabled action is not highlighted', (tester) async {
      await show(tester, ComposerSpec(actions: [_action('a', enabled: false)]));
      final idle = glyphOf(tester, 'a');
      final pointer = await mouse(tester);

      await pointer.moveTo(tester.getCenter(button('a')));
      await tester.pump();

      expect(glyphOf(tester, 'a'), idle);
    });

    testWidgets('a primary action keeps its own colours', (tester) async {
      await show(tester, ComposerSpec(actions: [_action('a', primary: true)]));
      final idle = glyphOf(tester, 'a');
      final pointer = await mouse(tester);

      await pointer.moveTo(tester.getCenter(button('a')));
      await tester.pump();

      expect(glyphOf(tester, 'a'), idle);
    });
  });

  group('press feedback', () {
    ChromeInk? inkOf(WidgetTester tester, String id) {
      final found = find.descendant(
        of: button(id),
        matching: find.byType(ChromeInk),
      );
      return found.evaluate().isEmpty ? null : tester.widget<ChromeInk>(found);
    }

    // Whether a press on [id] bounces it: its scale takes the press.
    bool scales(WidgetTester tester, String id) =>
        tester
            .widget<ScalePressable>(
              find.descendant(
                of: button(id),
                matching: find.byType(ScalePressable),
              ),
            )
            .onPressed !=
        null;

    double glyphOpacity(WidgetTester tester, String id) {
      final opacity = find.ancestor(
        of: find.descendant(
          of: button(id),
          matching: find.byType(AnimatedChromeIcon),
        ),
        matching: find.byType(FadeTransition),
      );
      return tester.widget<FadeTransition>(opacity.first).opacity.value;
    }

    ComposerSpec spec({VoidCallback? onTap}) => ComposerSpec(
      actions: [
        _action('attach', placement: ActionPlacement.leading, onTap: onTap),
        _action('send', primary: true, onTap: () {}),
      ],
    );

    testWidgets('on Android an action ripples in a 40 dp disc in the list '
        'selector colour, and the primary bounces instead', (tester) async {
      await show(tester, spec(onTap: () {}));

      final ink = inkOf(tester, 'attach')!;
      expect(ink.kind, ChromeInkKind.ripple);
      expect(ink.circleRadius, 20);
      expect(ink.color.a, closeTo(0x0F / 0xFF, 0.001));
      expect(scales(tester, 'attach'), isFalse);

      expect(inkOf(tester, 'send')!.onTap, isNull, reason: 'no ripple');
      expect(scales(tester, 'send'), isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('on iOS a press dims the glyph to 0.4 and it comes back over '
        '0.2 s; the tap still lands', (tester) async {
      var taps = 0;
      await show(tester, spec(onTap: () => taps++));
      expect(inkOf(tester, 'attach')!.kind, ChromeInkKind.highlight);
      expect(glyphOpacity(tester, 'attach'), 1);

      final gesture = await tester.startGesture(
        tester.getCenter(button('attach')),
      );
      await tester.pump();
      expect(glyphOpacity(tester, 'attach'), 0.4);

      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(glyphOpacity(tester, 'attach'), closeTo(0.7, 0.05));
      await tester.pump(const Duration(milliseconds: 120));
      expect(glyphOpacity(tester, 'attach'), 1);
      expect(taps, 1);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('on a desktop every action, the primary too, takes the '
        'pointer ripple in a 40 px disc and does not scale', (tester) async {
      await show(tester, spec(onTap: () {}));

      for (final id in ['attach', 'send']) {
        final ink = inkOf(tester, id)!;
        expect(ink.kind, ChromeInkKind.pointer, reason: id);
        expect(ink.circleRadius, 20, reason: id);
        expect(ink.hoverColor, isNull, reason: 'the glyph is the hover');
        expect(scales(tester, id), isFalse, reason: id);
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets(
      'an action that cannot act takes no press',
      (tester) async {
        await show(tester, spec());

        expect(inkOf(tester, 'attach')?.onTap, isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  });

  group('visibility and enabled', () {
    testWidgets('an invisible action takes no part in the layout', (
      tester,
    ) async {
      await show(
        tester,
        ComposerSpec(actions: [_action('a'), _action('b', visible: false)]),
      );

      expect(button('a'), findsOneWidget);
      expect(button('b'), findsNothing);
    });

    testWidgets('a tap reaches the handler of an enabled action', (
      tester,
    ) async {
      var taps = 0;
      await show(
        tester,
        ComposerSpec(actions: [_action('a', onTap: () => taps++)]),
      );

      await tester.tap(button('a'));
      await tester.pump();

      expect(taps, 1);
    });

    testWidgets('a disabled action ignores taps', (tester) async {
      var taps = 0;
      await show(
        tester,
        ComposerSpec(
          actions: [_action('a', enabled: false, onTap: () => taps++)],
        ),
      );

      await tester.tap(button('a'));
      await tester.pump();

      expect(taps, 0);
    });

    testWidgets('a disabled spec makes every action inert', (tester) async {
      var taps = 0;
      await show(
        tester,
        ComposerSpec(
          enabled: false,
          actions: [_action('a', onTap: () => taps++)],
        ),
      );

      await tester.tap(button('a'));
      await tester.pump();

      expect(taps, 0);
    });

    testWidgets('busy stops the primary action only', (tester) async {
      var send = 0;
      var other = 0;
      await show(
        tester,
        ComposerSpec(
          busy: true,
          actions: [
            _action('send', primary: true, onTap: () => send++),
            _action('attach', onTap: () => other++),
          ],
        ),
      );

      await tester.tap(button('send'));
      await tester.tap(button('attach'));
      await tester.pump();

      expect(send, 0);
      expect(other, 1);
    });

    testWidgets('changing the icon of an id keeps the one button', (
      tester,
    ) async {
      await show(
        tester,
        ComposerSpec(actions: [_action('main', icon: ChromeIconId.voice)]),
      );
      final element = tester.element(button('main'));

      await show(
        tester,
        ComposerSpec(actions: [_action('main', icon: ChromeIconId.send)]),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.element(button('main')), same(element));
    });

    testWidgets(
      'turning primary with its icon keeps the glyph, so the icon morphs '
      'from the one to the other',
      (tester) async {
        Finder glyph() => find.descendant(
          of: button('main'),
          matching: find.byType(AnimatedChromeIcon),
        );
        await show(
          tester,
          ComposerSpec(actions: [_action('main', icon: ChromeIconId.voice)]),
        );
        final before = tester.element(glyph());

        await show(
          tester,
          ComposerSpec(
            actions: [_action('main', icon: ChromeIconId.send, primary: true)],
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.element(glyph()), same(before), reason: 'to primary');

        await show(
          tester,
          ComposerSpec(actions: [_action('main', icon: ChromeIconId.voice)]),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.element(glyph()), same(before), reason: 'and back');
      },
      variant: TargetPlatformVariant.all(),
    );
  });

  group('placement', () {
    testWidgets('leading is before the field and trailing after, in LTR', (
      tester,
    ) async {
      await show(
        tester,
        ComposerSpec(
          actions: [
            _action('lead', placement: ActionPlacement.leading),
            _action('trail'),
          ],
        ),
      );

      final lead = tester.getCenter(button('lead')).dx;
      final field = tester.getCenter(find.byType(ExtendedTextField)).dx;
      final trail = tester.getCenter(button('trail')).dx;
      expect(lead, lessThan(field));
      expect(trail, greaterThan(field));
    });

    testWidgets('mirrors in RTL', (tester) async {
      await show(
        tester,
        ComposerSpec(
          actions: [
            _action('lead', placement: ActionPlacement.leading),
            _action('trail'),
          ],
        ),
        direction: TextDirection.rtl,
      );

      final lead = tester.getCenter(button('lead')).dx;
      final field = tester.getCenter(find.byType(ExtendedTextField)).dx;
      final trail = tester.getCenter(button('trail')).dx;
      expect(lead, greaterThan(field));
      expect(trail, lessThan(field));
    });

    testWidgets('keeps spec order within a placement', (tester) async {
      await show(
        tester,
        ComposerSpec(actions: [_action('first'), _action('second')]),
      );

      expect(
        tester.getCenter(button('first')).dx,
        lessThan(tester.getCenter(button('second')).dx),
      );
    });
  });

  group('focus', () {
    testWidgets('a pointer tap on an action leaves the field focused', (
      tester,
    ) async {
      await show(tester, ComposerSpec(actions: [_action('a', onTap: () {})]));
      controller.requestFocus();
      await tester.pump();
      expect(controller.hasFocus, isTrue);

      await tester.tap(button('a'));
      await tester.pump();

      expect(controller.hasFocus, isTrue);
    });

    testWidgets(
      'a mouse click on an action leaves the field focused on a desktop',
      (tester) async {
        // There a text field lets go of its focus on a mouse press outside
        // its tap region.
        await show(tester, ComposerSpec(actions: [_action('a', onTap: () {})]));
        controller.requestFocus();
        await tester.pump();

        await tester.tap(button('a'), kind: PointerDeviceKind.mouse);
        await tester.pump();

        expect(controller.hasFocus, isTrue);
      },
      variant: TargetPlatformVariant.desktop(),
    );
  });

  group('wrap', () {
    testWidgets('the wrapper is built around the rendered button', (
      tester,
    ) async {
      await show(
        tester,
        ComposerSpec(
          actions: [
            _action(
              'a',
              wrap: (context, child) =>
                  KeyedSubtree(key: const ValueKey('wrapper'), child: child),
            ),
          ],
        ),
      );

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('wrapper')),
          matching: button('a'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a tap still reaches the action through the wrapper', (
      tester,
    ) async {
      var taps = 0;
      await show(
        tester,
        ComposerSpec(
          actions: [
            _action(
              'a',
              onTap: () => taps++,
              wrap: (context, child) => MouseRegion(child: child),
            ),
          ],
        ),
      );

      await tester.tap(button('a'));
      await tester.pump();

      expect(taps, 1);
    });

    testWidgets('the wrapper sees the pointer entering the button', (
      tester,
    ) async {
      var entered = 0;
      await show(
        tester,
        ComposerSpec(
          actions: [
            _action(
              'a',
              wrap: (context, child) =>
                  MouseRegion(onEnter: (_) => entered++, child: child),
            ),
          ],
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      await mouse.moveTo(tester.getCenter(button('a')));
      await tester.pump();

      expect(entered, 1);
    });

    testWidgets('an invisible action is not wrapped', (tester) async {
      var built = 0;
      await show(
        tester,
        ComposerSpec(
          actions: [
            _action(
              'a',
              visible: false,
              wrap: (context, child) {
                built++;
                return child;
              },
            ),
          ],
        ),
      );

      expect(built, 0);
    });

    testWidgets('a wrapper on one action leaves the others as they were', (
      tester,
    ) async {
      await show(tester, ComposerSpec(actions: [_action('a'), _action('b')]));
      final before = tester.state(button('b'));

      await show(
        tester,
        ComposerSpec(
          actions: [
            _action('a', wrap: (context, child) => child),
            _action('b'),
          ],
        ),
      );

      expect(tester.state(button('b')), same(before));
    });
  });

  group('icon morph', () {
    // The composer's toggles: the emoji page and the keyboard, the attach
    // button and the animated-image page.
    for (final (from, to) in [
      (ChromeIconId.emoji, ChromeIconId.keyboard),
      (ChromeIconId.keyboard, ChromeIconId.emoji),
      (ChromeIconId.attach, ChromeIconId.gif),
      (ChromeIconId.gif, ChromeIconId.attach),
    ]) {
      testWidgets('${from.value} to ${to.value} morphs the stock font glyphs '
          'through morphnext', (tester) async {
        // A bundle of the test's own: morphnext keeps what it read per
        // bundle, as futures an earlier test's zone would never complete.
        final bundle = _OwnBundle();
        Future<void> showIcon(ChromeIconId icon) => tester.pumpWidget(
          composerHarness(
            DefaultAssetBundle(
              bundle: bundle,
              child: ComposerView(
                controller: controller,
                spec: ComposerSpec(
                  actions: [_action('toggle', icon: icon, onTap: () {})],
                ),
              ),
            ),
          ),
        );
        final morph = find.descendant(
          of: button('toggle'),
          matching: find.byType(AnimatedMorphIcon),
        );
        await showIcon(from);
        final first = tester.state(morph);
        await showIcon(to);

        expect(
          ChromeIconRegistry.stock.painterFor(to),
          isA<ChromeIconPainter$Font>(),
        );
        expect(tester.state(morph), same(first), reason: 'one glyph morphs');
        // The outlines are read off the bundle (real I/O); then the morph
        // paints them, not a swap of plain icons.
        final outlines = find.descendant(
          of: morph,
          matching: find.byType(CustomPaint),
        );
        for (var i = 0; i < 200 && outlines.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump();
        }
        expect(outlines, findsOneWidget);
        await tester.pumpAndSettle();
      });
    }
  });

  group('active', () {
    Color glyphOf(WidgetTester tester, String id) => tester
        .widget<AnimatedChromeIcon>(
          find.descendant(
            of: button(id),
            matching: find.byType(AnimatedChromeIcon),
          ),
        )
        .color!;

    testWidgets('an active action draws its glyph in the accent colour', (
      tester,
    ) async {
      await show(
        tester,
        ComposerSpec(
          actions: [
            _action('a', onTap: () {}),
            _action('b', onTap: () {}, active: true),
          ],
        ),
      );
      final tokens = ChromeThemeScope.actionOf(
        tester.element(find.byType(ComposerView)),
      );

      expect(glyphOf(tester, 'a'), tokens.icon);
      expect(glyphOf(tester, 'b'), tokens.send);
    });

    testWidgets('an active action is announced as selected', (tester) async {
      final handle = tester.ensureSemantics();
      await show(
        tester,
        ComposerSpec(
          actions: [
            _action('a', onTap: () {}),
            _action('b', onTap: () {}, active: true),
          ],
        ),
      );

      Tristate selected(String label) => tester
          .getSemantics(find.bySemanticsLabel(label))
          .getSemanticsData()
          .flagsCollection
          .isSelected;
      expect(selected('Label a'), isNot(Tristate.isTrue));
      expect(selected('Label b'), Tristate.isTrue);
      handle.dispose();
    });
  });
  group('primary style', () {
    Finder discOf(String id) => find.descendant(
      of: button(id),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).shape == BoxShape.circle,
      ),
    );

    Color glyphOf(WidgetTester tester, String id) => tester
        .widget<AnimatedChromeIcon>(
          find.descendant(
            of: button(id),
            matching: find.byType(AnimatedChromeIcon),
          ),
        )
        .color!;

    testWidgets('by default the primary action is a filled disc', (
      tester,
    ) async {
      await show(
        tester,
        ComposerSpec(actions: [_action('a', primary: true, onTap: () {})]),
      );
      final tokens = ChromeThemeScope.actionOf(
        tester.element(find.byType(ComposerView)),
      );
      expect(discOf('a'), findsOneWidget);
      expect(glyphOf(tester, 'a'), tokens.onSend);
    });

    testWidgets('the glyph style draws the bare glyph in the send colour', (
      tester,
    ) async {
      await tester.pumpWidget(
        composerHarness(
          ComposerView(
            controller: controller,
            primaryStyle: ComposerPrimaryStyle.glyph,
            spec: ComposerSpec(
              actions: [
                _action('a', primary: true, onTap: () {}),
                _action('b', onTap: () {}),
              ],
            ),
          ),
        ),
      );
      final tokens = ChromeThemeScope.actionOf(
        tester.element(find.byType(ComposerView)),
      );
      expect(discOf('a'), findsNothing);
      expect(glyphOf(tester, 'a'), tokens.send);
      expect(glyphOf(tester, 'b'), tokens.icon, reason: 'others unchanged');
    });

    testWidgets('a disabled glyph-style primary is dimmed', (tester) async {
      await tester.pumpWidget(
        composerHarness(
          ComposerView(
            controller: controller,
            primaryStyle: ComposerPrimaryStyle.glyph,
            spec: ComposerSpec(
              actions: [_action('a', primary: true, enabled: false)],
            ),
          ),
        ),
      );
      final tokens = ChromeThemeScope.actionOf(
        tester.element(find.byType(ComposerView)),
      );
      expect(discOf('a'), findsNothing);
      expect(glyphOf(tester, 'a').a, lessThan(tokens.send.a));
    });
  });
}

/// The test bundle under an identity of its own.
final class _OwnBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => rootBundle.load(key);
}
