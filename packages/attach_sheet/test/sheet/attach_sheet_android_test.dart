import 'dart:async';

import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sheet_rig.dart';

void main() {
  const policy = AttachSheetPolicy.android();
  // 400 x 800 with a 24 status bar.
  final rest = policy.collapsedTop(
    const Size(400, 800),
    const EdgeInsets.only(top: 24),
  );
  const pinned = 24.0;
  // Docked, the sheet's top stands the bleed under the edge drawn at the
  // status bar: its first row 7 under the pinned bar.
  final docked = pinned + policy.topBleed(const Size(400, 800));

  group('open', () {
    testWidgets('springs up from the bottom edge to its rest', (tester) async {
      final rig = await SheetRig.open(tester, policy: policy, settle: false);
      expect(rig.top, 800);

      // The open starts on the frame after the sheet's first layout, its
      // whole height below the rest.
      await tester.pump();
      await tester.pump();
      expect(rig.top, closeTo(rest + 800, 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(rig.top, inExclusiveRange(rest, 800));

      await tester.pumpAndSettle();
      expect(rig.top, closeTo(rest, 0.5));
    });

    testWidgets('the spring overshoots the rest (damping 0.75)', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy, settle: false);
      var highest = 800.0;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (rig.top < highest) highest = rig.top;
      }
      expect(highest, lessThan(rest - 1));
    });

    testWidgets('the scrim waits 20 ms, then overshoots to 51/255 by 420', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy, settle: false);
      await tester.pump(const Duration(milliseconds: 19));
      expect(rig.dim, 0);

      var peak = 0.0;
      for (var t = 0; t < 420; t += 10) {
        await tester.pump(const Duration(milliseconds: 10));
        if (rig.dim > peak) peak = rig.dim;
      }
      expect(peak, greaterThan(51 / 255 + 0.001));
      await tester.pumpAndSettle();
      expect(rig.dim, closeTo(51 / 255, 0.002));
    });

    testWidgets('tells the host it opened', (tester) async {
      final host = RecordingHost();
      await SheetRig.open(tester, policy: policy, host: host);
      expect(host.calls, ['opened']);
    });
  });

  group('expand', () {
    testWidgets('a drag up raises the sheet, then scrolls the page', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy);

      await rig.drag(-100);
      await tester.pump();
      expect(rig.top, closeTo(rest - 100, 1));
      expect(rig.scrolled, 0);

      await rig.drag(-(rest - docked) + 100 - 150);
      await tester.pumpAndSettle();
      expect(rig.top, pinned);
      expect(rig.scrolled, closeTo(150, 1));
    });

    testWidgets('the pinned bar fades in over 380 ms once pinned, '
        'easing out on a quintic', (tester) async {
      final rig = await SheetRig.open(
        tester,
        policy: policy,
        header: const SizedBox(height: 56),
      );
      Opacity header() => tester.widget<Opacity>(
        find.byKey(const ValueKey('attach-sheet-header')),
      );
      expect(header().opacity, 0);

      await rig.drag(-(rest - pinned) - 10);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(
        header().opacity,
        closeTo(const Cubic(0.23, 1, 0.32, 1).transform(90 / 380), 0.02),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(header().opacity, 1);
      final sheet = AttachSheetController.of(
        tester.element(find.byKey(const ValueKey('attach-sheet-header'))),
      );
      expect(sheet.pinned.value, 1);
    });

    testWidgets('crossing 44 under the status bar mid-drag, the edge runs up '
        'to it and the pinned bar comes, on their own time, while the rows '
        'stay on the finger; crossing back, both go back the same way', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy);
      final sheet = AttachSheetController.of(
        tester.element(find.byKey(const ValueKey('row-1'))),
      );
      double row() => tester.getTopLeft(find.byKey(const ValueKey('row-0'))).dy;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('row-1'))),
      );
      // Up to 50 under the status bar: not yet (past the touch slop first).
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await gesture.moveBy(Offset(0, pinned + 50 - sheet.top.value));
      await tester.pump();
      expect(sheet.top.value - pinned, closeTo(50, 1));
      expect(sheet.pinned.value, 0);
      expect(rig.top, closeTo(sheet.top.value, 0.5));

      // 10 more: across the line.
      await gesture.moveBy(const Offset(0, -10));
      await tester.pump();
      final rowAt = row();
      await tester.pump(const Duration(milliseconds: 40));
      expect(row(), rowAt, reason: 'the rows stay with the finger');
      expect(sheet.pinned.value, inExclusiveRange(0.1, 0.9));
      final half = sheet.pinned.value;
      final content = sheet.top.value;
      expect(rig.top, closeTo(content - (docked - pinned) * half, 1));
      await tester.pump(const Duration(milliseconds: 350));
      expect(sheet.pinned.value, 1);
      // The edge the bleed above the content: at the status bar once docked.
      expect(rig.top, closeTo(sheet.top.value - (docked - pinned), 0.5));

      // Back down across it: the edge runs back on its own time.
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(sheet.pinned.value, inExclusiveRange(0.1, 0.9));
      await tester.pump(const Duration(milliseconds: 350));
      expect(sheet.pinned.value, 0);
      expect(rig.top, closeTo(sheet.top.value, 0.5));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('left with its edge within 56 of the top it docks by '
        'itself, its first row 7 under the pinned bar, easing out over 300 '
        'ms and its share of the height', (tester) async {
      final rig = await SheetRig.open(tester, policy: policy);
      final sheet = AttachSheetController.of(
        tester.element(find.byKey(const ValueKey('row-1'))),
      );

      // The edge 50 under the status bar: within the zone.
      await rig.drag(-(rest - pinned) + 50);
      await tester.pump();
      final from = sheet.top.value;
      expect(from - pinned, closeTo(50, 1));
      // 300 ms and 300 more for the share of the viewport moved.
      final viewport = 800 - docked;
      final ms = 300 * (1 + (from - docked) / viewport);
      await tester.pump(Duration(milliseconds: (ms / 2).round()));
      const t = 0.5;
      const eased = 1 - (1 - t) * (1 - t) * (1 - t) * (1 - t) * (1 - t);
      expect(sheet.top.value, closeTo(from + (docked - from) * eased, 1.5));
      await tester.pumpAndSettle();
      expect(sheet.top.value, closeTo(docked, 0.5));
      expect(rig.top, pinned, reason: 'its edge at the status bar');
      expect(policy.pinSnapZone(const Size(400, 800)), 56);
    });

    testWidgets('pulled down from the top a little (its edge still within '
        '56) and let go, it docks back; pulled further it stays', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy);
      final sheet = AttachSheetController.of(
        tester.element(find.byKey(const ValueKey('row-1'))),
      );
      unawaited(sheet.expand());
      await tester.pumpAndSettle();
      expect(rig.top, pinned);
      expect(sheet.top.value, closeTo(docked, 0.5));

      await rig.drag(10);
      await tester.pumpAndSettle();
      expect(sheet.top.value, closeTo(docked, 0.5));

      // 30 down: the edge 69 under the status bar, past the zone.
      await rig.drag(30);
      await tester.pumpAndSettle();
      expect(sheet.top.value, closeTo(docked + 30, 1));
    });

    testWidgets('left further down than 56 it stays where it is', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy);

      await rig.drag(-(rest - pinned) + 80);
      await tester.pumpAndSettle();

      expect(rig.top, closeTo(pinned + 80, 1));
    });

    testWidgets("a header's growth counts: the zone is from the edge drawn", (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy);
      final sheet = AttachSheetController.of(
        tester.element(find.byKey(const ValueKey('row-1'))),
      );
      final grown = ValueNotifier<double>(26);
      addTearDown(grown.dispose);
      sheet.topExtension = grown;
      await tester.pump();
      // 70 below the top, its edge 44 below: within the zone.
      await rig.drag(-(rest - pinned) + 70);
      await tester.pumpAndSettle();
      expect(rig.top, pinned);
    });

    testWidgets('a fling down from the top goes to the rest, not past it', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy);
      rig.controller.expand().ignore();
      await tester.pumpAndSettle();

      await rig.fling(rest - docked, 3000);
      await tester.pumpAndSettle();
      expect(rig.closed, isFalse);
      expect(rig.top, closeTo(rest, 1));
    });

    testWidgets('left below the header line it stays where it is', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy);

      await rig.drag(-120);
      await tester.pumpAndSettle();

      expect(rig.top, closeTo(rest - 120, 1));
    });

    testWidgets('the controller expands it', (tester) async {
      final rig = await SheetRig.open(tester, policy: policy);
      rig.controller.expand().ignore();
      await tester.pumpAndSettle();
      expect(rig.top, pinned);
    });
  });

  group('dismiss', () {
    testWidgets('a pull past 0.8 cm dismisses', (tester) async {
      final host = RecordingHost();
      final rig = await SheetRig.open(tester, policy: policy, host: host);

      await rig.drag(52);
      await tester.pumpAndSettle();

      expect(rig.outcome, const AttachOutcome.cancelled());
      expect(host.calls, ['opened', 'closed']);
      expect(find.byKey(const ValueKey('attach-sheet')), findsNothing);
    });

    testWidgets('a shorter pull springs back over 250 ms per 0.8 cm', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy);

      await rig.drag(40);
      await tester.pump();
      expect(rig.top, closeTo(rest + 40, 1));
      // 250 * 40 / 50.39 is about 198 ms.
      await tester.pump(const Duration(milliseconds: 100));
      expect(rig.top, inExclusiveRange(rest, rest + 40));
      await tester.pump(const Duration(milliseconds: 100));
      expect(rig.top, closeTo(rest, 0.5));
      expect(rig.closed, isFalse);
    });

    // A fling needs a long gesture to be measured, so the page is first
    // scrolled 60 into its rows (the sheet pinned); the fling takes the page
    // back to its start and lowers the sheet the last 40, short of 0.8 cm.
    Future<SheetRig> scrolledIn(WidgetTester tester) async {
      final rig = await SheetRig.open(tester, policy: policy);
      await rig.drag(-(rest - docked) - 60);
      await tester.pumpAndSettle();
      expect(rig.scrolled, closeTo(60, 1));
      return rig;
    }

    testWidgets('a fling at 3500 physical px/s dismisses', (tester) async {
      final rig = await scrolledIn(tester);
      rig.controller.collapse().ignore();
      await tester.pumpAndSettle();
      await rig.fling(100, 3600 / 3);
      await tester.pumpAndSettle();

      expect(rig.closed, isTrue);
    });

    testWidgets('a slower fling over a short pull springs back', (
      tester,
    ) async {
      final rig = await scrolledIn(tester);
      rig.controller.collapse().ignore();
      await tester.pumpAndSettle();
      await rig.fling(100, 3000 / 3);
      await tester.pumpAndSettle();

      expect(rig.closed, isFalse);
      expect(rig.top, closeTo(rest, 0.5));
    });

    testWidgets('closes in 250 ms on an ease out, going down its whole '
        'height and 10 from where it is', (tester) async {
      final rig = await SheetRig.open(tester, policy: policy);

      await rig.tapAbove();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      const ease = Cubic(0, 0, 0.58, 1);
      expect(rig.top, closeTo(rest + 810 * ease.transform(0.5), 2));
      await tester.pump(const Duration(milliseconds: 130));
      await tester.pump();
      expect(rig.closed, isTrue);
    });

    testWidgets('a tap above dismisses unless a page turned it off', (
      tester,
    ) async {
      final rig = await SheetRig.open(tester, policy: policy);
      rig.controller.dismissesOnTapAbove = false;

      await rig.tapAbove();
      await tester.pumpAndSettle();
      expect(rig.closed, isFalse);

      rig.controller.dismissesOnTapAbove = true;
      await rig.tapAbove();
      await tester.pumpAndSettle();
      expect(rig.closed, isTrue);
    });
  });

  group('discard guard', () {
    testWidgets('a selection asks "Discard selection?" first', (tester) async {
      final rig = await SheetRig.open(tester, policy: policy);
      rig.selection.toggle(AttachItems.photo('p'));

      await rig.tapAbove();
      await tester.pumpAndSettle();
      expect(find.text('Discard selection?'), findsOneWidget);
      expectChromeText(tester, within: find.byType(ChromeAlert));
      // The chrome's alert: the title, the line under it, two actions.
      expect(
        find.text('Do you want to close the attach menu?'),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(rig.closed, isFalse);
      expect(find.text('Discard selection?'), findsNothing);

      await rig.tapAbove();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(rig.closed, isTrue);
    });

    testWidgets('a pull to dismiss with a selection asks with the sheet '
        'where the pull left it; Cancel springs it back, Discard closes it '
        'from there', (tester) async {
      final rig = await SheetRig.open(tester, policy: policy);
      rig.selection.toggle(AttachItems.photo('p'));

      await rig.drag(80);
      await tester.pumpAndSettle();

      expect(rig.closed, isFalse);
      expect(find.text('Discard selection?'), findsOneWidget);
      final left = rig.top;
      expect(left, greaterThan(rest + 40), reason: 'stays where pulled');

      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(rig.top, lessThan(left), reason: 'the keep spring');
      await tester.pumpAndSettle();
      expect(rig.top, closeTo(rest, 0.5));

      await rig.drag(80);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(rig.closed, isTrue);
    });

    testWidgets('Back closes a menu over the sheet alone; two in a row close '
        'it, then the sheet', (tester) async {
      final rig = await SheetRig.open(
        tester,
        policy: const AttachSheetPolicy.android(),
      );
      void open() => unawaited(
        AttachMenu.show(
          tester.element(find.byKey(const ValueKey('attach-sheet'))),
          anchor: const Rect.fromLTWH(340, 700, 48, 48),
          entries: [
            AttachMenuEntry(id: 'a', label: 'Row', onSelected: (_) async {}),
          ],
        ),
      );
      open();
      await tester.pumpAndSettle();
      expect(find.text('Row'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Row'), findsNothing);
      expect(rig.closed, isFalse);

      open();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Row'), findsNothing);
      expect(rig.closed, isTrue);
    });

    testWidgets('Back asks too', (tester) async {
      final rig = await SheetRig.open(tester, policy: policy);
      rig.selection.toggle(AttachItems.photo('p'));

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Discard selection?'), findsOneWidget);
      expect(rig.closed, isFalse);
    });
  });

  group('keyboard', () {
    testWidgets('a keyboard that was up returns 200 ms after close', (
      tester,
    ) async {
      final host = RecordingHost();
      final rig = await SheetRig.open(
        tester,
        policy: policy,
        host: host,
        opening: const AttachSheetOpening(keyboardWasUp: true),
      );

      await rig.tapAbove();
      while (!host.calls.contains('closed')) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(host.calls, ['opened', 'closed']);

      await tester.pump(const Duration(milliseconds: 199));
      expect(host.calls, isNot(contains('restoreKeyboard')));
      await tester.pump(const Duration(milliseconds: 1));
      expect(host.calls.last, 'restoreKeyboard');
    });

    testWidgets("opened as the host's keyboard goes, the sheet springs up "
        'from the bottom edge to its rest over the whole window', (
      tester,
    ) async {
      addTearDown(tester.view.resetViewInsets);
      void inset(double bottom) => tester.view.viewInsets = FakeViewPadding(
        bottom: bottom * tester.view.devicePixelRatio,
      );
      inset(300);
      final rig = await SheetRig.open(tester, policy: policy, settle: false);
      // The open starts on the frame after the sheet's first layout, its
      // whole height below the rest over the whole window.
      await tester.pump();
      await tester.pump();
      expect(rig.top, closeTo(rest + 800, 1), reason: 'opens from the edge');
      // The host's keyboard goes down over the open's first frames.
      final tops = [rig.top];
      for (final bottom in const <double>[240, 160, 80, 0]) {
        inset(bottom);
        await tester.pump(const Duration(milliseconds: 16));
        tops.add(rig.top);
      }
      expect(tops.last, greaterThan(rest + 100), reason: 'still on its way');
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], lessThanOrEqualTo(tops[i - 1]), reason: 'frame $i');
      }
      await tester.pumpAndSettle();
      expect(rig.top, closeTo(rest, 0.5));
    });

    testWidgets('no keyboard at open, none after', (tester) async {
      final host = RecordingHost();
      final rig = await SheetRig.open(tester, policy: policy, host: host);
      await rig.tapAbove();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(host.calls, ['opened', 'closed']);
    });
  });

  testWidgets('the bottom bar stays at the bottom and leaves with the sheet', (
    tester,
  ) async {
    final rig = await SheetRig.open(
      tester,
      policy: policy,
      bottomBar: const SizedBox(key: ValueKey('bar'), height: 60),
    );
    final bar = find.byKey(const ValueKey('bar'));
    expect(tester.getBottomLeft(bar).dy, closeTo(800, 0.01));

    await rig.drag(-100);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(bar).dy, closeTo(800, 0.01));

    await rig.drag(130);
    await tester.pump();
    expect(tester.getBottomLeft(bar).dy, closeTo(830, 1));
  });

  testWidgets('reduce motion opens and closes at once', (tester) async {
    final rig = await SheetRig.open(
      tester,
      policy: policy,
      speed: ChromeMotionSpeed.instant,
      settle: false,
    );
    await tester.pump();
    expect(rig.top, closeTo(rest, 0.5));
  });

  testWidgets('at its top the sheet fills the status bar band and meets the '
      "screen's top square, as the pack sheet's frame does", (tester) async {
    final rig = await SheetRig.open(tester, policy: policy);
    final band = find.byKey(const ValueKey('attach-sheet-band'));
    // At rest, far from the top: no band.
    expect(tester.getSize(band).height, 0);

    unawaited(rig.controller.expand());
    await tester.pumpAndSettle();
    expect(rig.top, 24);
    expect(tester.getRect(band), const Rect.fromLTWH(0, 0, 400, 24));
    final clip = tester.widget<ClipRRect>(
      find
          .descendant(
            of: find.byKey(const ValueKey('attach-sheet')),
            matching: find.byType(ClipRRect),
          )
          .first,
    );
    expect(clip.borderRadius, BorderRadius.zero);
  });

  testWidgets('while the band grows it and the sheet are one round shape: no '
      'corner of the sheet shows under the band', (tester) async {
    final rig = await SheetRig.open(tester, policy: policy);
    final band = find.byKey(const ValueKey('attach-sheet-band'));
    final sheet = find.byKey(const ValueKey('attach-sheet'));
    RRect clipOf(Finder of) {
      final clip = find.descendant(of: of, matching: find.byType(ClipRRect));
      return tester
          .widget<ClipRRect>(clip.first)
          .clipper!
          .getClip(tester.getSize(clip.first))
          .shift(tester.getTopLeft(clip.first));
    }

    unawaited(rig.controller.expand());
    var between = 0;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 8));
      final height = tester.getSize(band).height;
      if (height <= 0.5 || height >= 23.5) continue;
      between++;
      final over = clipOf(band);
      final under = clipOf(sheet);
      // One outline: the same top and the same corners.
      expect(under.top, closeTo(over.top, 0.01));
      expect(under.tlRadius, over.tlRadius);
      expect(under.trRadius, over.trRadius);
      expect(over.tlRadiusY, greaterThan(0));
      expect(over.top, closeTo(tester.getRect(band).top, 0.01));
      // The band's part of it reaches past the corners.
      expect(over.bottom, greaterThanOrEqualTo(over.top + over.tlRadiusY));
    }
    expect(between, greaterThan(0));
  });

  testWidgets('one fling down on a scrolled list at the top carries through '
      'its start to the rest: the list and the sheet are one list', (
    tester,
  ) async {
    final rig = await SheetRig.open(tester, policy: policy);
    rig.controller.expand().ignore();
    await tester.pumpAndSettle();
    expect(rig.top, pinned);
    tester.state<ScrollableState>(find.byType(Scrollable)).position.jumpTo(400);
    await tester.pump();

    // A real flick: 120 px at 4000 px/s, from the list, at the device's
    // frame rate (a coarse pump would step over the carry's first frames).
    await tester.flingFrom(const Offset(200, 400), const Offset(0, 120), 4000);
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(rig.scrolled, 0);
    expect(rig.top, closeTo(rest, 1), reason: 'not held at the top');
    expect(rig.closed, isFalse);
  });

  testWidgets("the page's viewport holds its size while the sheet moves: "
      'the sheet top is the page padding, not a resize', (tester) async {
    final rig = await SheetRig.open(tester, policy: policy);
    double viewport() => tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .viewportDimension;
    final atRest = viewport();
    final gesture = await tester.startGesture(const Offset(200, 500));
    final seen = <double>{};
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump();
      seen.add(viewport());
    }
    await gesture.up();
    rig.controller.expand().ignore();
    await tester.pumpAndSettle();
    seen.add(viewport());
    expect(seen, {atRest});
  });
}
