import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const android = AttachSheetPolicy.android();
  const ios = AttachSheetPolicy.ios();

  group('Android geometry', () {
    test('rests at 2/5 of the whole window in portrait: the first row '
        "there, the sheet's edge 24 above it", () {
      // 800 tall with a 24 status bar and a 48 navigation bar: the first
      // row at 24 + 320 + 56 - 52 = 348, the edge 11 + 13 above it.
      expect(
        android.collapsedTop(
          const Size(400, 800),
          const EdgeInsets.only(top: 24, bottom: 48),
        ),
        closeTo(324, 0.01),
      );
    });

    test('rests at 1/3.5 of the height in landscape', () {
      expect(
        android.collapsedTop(const Size(800, 400), EdgeInsets.zero),
        closeTo(400 / 3.5 - 4 - 24, 0.01),
      );
    });

    test('the rest rises with the keyboard; the caption does not expand', () {
      expect(android.restRisesWithKeyboard, isTrue);
      expect(android.expandsOnCaptionFocus, isFalse);
      expect(ios.restRisesWithKeyboard, isFalse);
    });

    test('pins under the status bar', () {
      expect(
        android.expandedTop(
          const Size(400, 800),
          const EdgeInsets.only(top: 24),
        ),
        24,
      );
    });

    test('its bar and what follows from it, by the screen', () {
      // Size: bar, the docked content's bleed, the line the bar shows at.
      for (final (size, bar, bleed, within) in const [
        (Size(400, 800), 56.0, 39.0, 44.0),
        (Size(800, 400), 48.0, 31.0, 36.0),
        (Size(800, 1280), 58.0, 41.0, 46.0),
        (Size(1280, 800), 58.0, 41.0, 46.0),
      ]) {
        expect(android.pinnedBarHeight(size), bar, reason: '$size');
        expect(android.topBleed(size), bleed, reason: '$size');
        expect(android.pinnedWithin(size), within, reason: '$size');
        expect(android.pinSnapZone(size), bar, reason: '$size');
      }
      expect(ios.pinnedBarHeight(const Size(390, 844)), 0);
    });

    test('corners of 24; the bar fades over 380 ms on a quintic', () {
      expect(android.cornerRadius, 24);
      expect(
        android.headerFade,
        const MotionSpec(Duration(milliseconds: 380), Cubic(0.23, 1, 0.32, 1)),
      );
      expect(android.floatFor(const Size(400, 800), EdgeInsets.zero), isNull);
    });

    test('dims to 51/255 over 400 ms with an overshoot, after 20 ms', () {
      expect(android.dimOpacity, closeTo(0.2, 0.001));
      expect(android.dimIn.duration, const Duration(milliseconds: 400));
      expect(android.dimIn.curve.transform(0.8), greaterThan(1));
      expect(android.dimDelay, const Duration(milliseconds: 20));
    });

    test('opens on a spring of damping 0.75, stiffness 350', () {
      expect(
        android.openMotion,
        AttachSheetMotion.spring(
          SpringDescription.withDampingRatio(
            mass: 1,
            stiffness: 350,
            ratio: 0.75,
          ),
        ),
      );
    });

    test('closes over 250 ms ease out', () {
      expect(
        android.closeMotion,
        const AttachSheetMotion.timed(
          MotionSpec(Duration(milliseconds: 250), Cubic(0, 0, 0.58, 1)),
        ),
      );
    });

    test('reopens the keyboard 200 ms after close', () {
      expect(android.keyboardReopenDelay, const Duration(milliseconds: 200));
      expect(ios.keyboardReopenDelay, isNull);
    });
  });

  group('Android release', () {
    AttachSheetRelease? release(
      double top, {
      double velocity = 0,
      double dpr = 3,
    }) => android.release(
      AttachSheetReleaseInput(
        top: top,
        collapsedTop: 400,
        expandedTop: 24,
        velocity: velocity,
        startedExpanded: false,
        devicePixelRatio: dpr,
      ),
    );

    test('past 0.8 cm below its rest it dismisses', () {
      // 0.8 cm is 50.39 logical pixels.
      expect(release(400 + 50.4), AttachSheetRelease.dismiss);
      expect(release(400 + 50.3), AttachSheetRelease.holdCollapsed);
    });

    test('moving up, it never dismisses: it goes back to its rest, however '
        'far below it', () {
      expect(
        release(400 + 54, velocity: -1303),
        AttachSheetRelease.holdCollapsed,
      );
      expect(
        release(400 + 300, velocity: -1),
        AttachSheetRelease.holdCollapsed,
      );
      // Still: past 0.8 cm it goes.
      expect(release(400 + 54), AttachSheetRelease.dismiss);
    });

    test('a downward fling of 3500 physical px/s dismisses', () {
      expect(release(410, velocity: 3500 / 3), AttachSheetRelease.dismiss);
      expect(
        release(410, velocity: 3499 / 3),
        AttachSheetRelease.holdCollapsed,
      );
      expect(
        release(410, velocity: 1200, dpr: 2),
        AttachSheetRelease.holdCollapsed,
      );
    });

    test('springs back over 250 ms for each 0.8 cm', () {
      final spec = android.holdMotion(50.394 / 2);
      expect(spec.duration.inMilliseconds, closeTo(125, 1));
      expect(spec.curve, const Cubic(0.25, 0.1, 0.25, 1));
    });

    test('between its rest and the top it flings with the page', () {
      expect(release(200, velocity: -800), AttachSheetRelease.fling);
      expect(release(24), isNull);
    });

    test(
      'docks at the top from within the action bar (56), as the list '
      'smooth-scrolls: 300 ms and its share of the viewport, on a quintic',
      () {
        expect(android.pinSnapZone(const Size(400, 800)), 56);
        final motion = android.dockMotion(40, 800) as AttachSheetMotion$Timed;
        expect(motion.spec.duration, const Duration(milliseconds: 315));
        expect(motion.spec.curve.transform(0.5), closeTo(1 - 1 / 32, 1e-9));
        final long = android.dockMotion(20000, 800) as AttachSheetMotion$Timed;
        expect(long.spec.duration, const Duration(milliseconds: 2000));
      },
    );
  });

  group('iOS geometry', () {
    test('raised, 10 under the status bar; at rest 0.2488 of the long side, '
        'floored, below that', () {
      const size = Size(390, 844);
      expect(ios.expandedTop(size, const EdgeInsets.only(top: 47)), 57);
      expect(
        ios.collapsedTop(const Size(390, 844), const EdgeInsets.only(top: 47)),
        // 47 + 10 + floor(209.98)
        266,
      );
    });

    test('0.15 on a narrow screen', () {
      expect(
        ios.collapsedTop(const Size(320, 568), EdgeInsets.zero),
        // 10 + floor(85.2)
        95,
      );
    });

    test('none in landscape', () {
      const size = Size(844, 390);
      const padding = EdgeInsets.only(top: 20);
      expect(ios.collapsedTop(size, padding), 0);
      expect(ios.expandedTop(size, padding), 0);
      expect(ios.floatFor(size, padding), isNull);
    });

    test('at rest 5 stand free at either side, going as the sheet rises', () {
      const size = Size(390, 844);
      final float = ios.floatFor(size, const EdgeInsets.only(bottom: 34))!;
      ({double scale, double topOffset, double bottomRadius}) at(double top) =>
          float.at(
            top: top,
            expandedTop: 57,
            collapsedTop: 266,
            width: size.width,
          );
      expect(at(266).scale, closeTo(380 / 390, 1e-9));
      expect(at(266).topOffset, 2);
      expect(at(266).bottomRadius, 45);
      expect(at(400), at(266), reason: 'below its rest as at it');
      expect(at(161.5).scale, closeTo(385 / 390, 1e-9));
      expect(at(161.5).topOffset, 1);
      expect(at(57), (scale: 1.0, topOffset: 0.0, bottomRadius: 0.0));
      expect(ios.floatFor(size, EdgeInsets.zero)!.bottomRadius, 22);
    });

    test('its tab bar: 240 for three tabs, 300 for four, else all but 20 a '
        'side', () {
      double bar(int tabs) => ios
          .tabWidths(List.filled(tabs, 30), 350)
          .fold(0, (sum, width) => sum + width);
      expect(ios.tabBar.sidePadding, 20);
      for (final (tabs, width) in const [
        (2, 350.0),
        (3, 240.0),
        (4, 300.0),
        (5, 350.0),
      ]) {
        expect(bar(tabs), closeTo(width, 1e-9), reason: '$tabs tabs');
      }
    });

    test('radius 38, grabber 36 x 5 at 5, dim 25 %', () {
      expect(ios.cornerRadius, 38);
      expect(
        ios.grabber,
        const AttachSheetGrabber(
          size: Size(36, 5),
          top: 5,
          fadesWithHeader: false,
        ),
      );
      expect(ios.dimOpacity, 0.25);
      expect(
        ios.dimIn,
        const MotionSpec(Duration(milliseconds: 300), Curves.linear),
      );
      expect(
        ios.dimOut,
        const MotionSpec(Duration(milliseconds: 250), Curves.easeInOut),
      );
    });

    test('no corner radius in landscape', () {
      expect(ios.cornerRadiusFor(const Size(844, 390)), 0);
      expect(ios.cornerRadiusFor(const Size(390, 844)), 38);
    });

    test('the pan stops while the keyboard is up', () {
      expect(ios.panDisabledWithKeyboard, isTrue);
      expect(android.panDisabledWithKeyboard, isFalse);
    });

    test('a pan past 40 with a selection asks first', () {
      expect(ios.discardPanThreshold, 40);
      expect(android.discardPanThreshold, isNull);
      expect(ios.discardWording, AttachDiscardWording.cancelSelection);
      expect(android.discardWording, AttachDiscardWording.discardSelection);
    });
  });

  group('iOS release', () {
    const collapsed = 210.0;
    const expanded = 47.0;

    AttachSheetRelease? release(
      double top, {
      double velocity = 0,
      bool startedExpanded = false,
    }) => ios.release(
      AttachSheetReleaseInput(
        top: top,
        collapsedTop: collapsed,
        expandedTop: expanded,
        velocity: velocity,
        startedExpanded: startedExpanded,
        devicePixelRatio: 3,
      ),
    );

    test('collapsed: past 60 down dismisses', () {
      expect(release(collapsed + 61), AttachSheetRelease.dismiss);
      expect(release(collapsed + 59), AttachSheetRelease.holdCollapsed);
    });

    test('collapsed: any way down at over 300 pt/s dismisses', () {
      expect(release(collapsed + 5, velocity: 301), AttachSheetRelease.dismiss);
      expect(
        release(collapsed + 5, velocity: 299),
        AttachSheetRelease.holdCollapsed,
      );
    });

    test('collapsed: up at over 300 pt/s or past half the inset expands', () {
      expect(
        release(collapsed - 10, velocity: -301),
        AttachSheetRelease.expand,
      );
      const half = (collapsed - expanded) / 2;
      expect(release(collapsed - half - 1), AttachSheetRelease.expand);
      expect(release(collapsed - half + 1), AttachSheetRelease.holdCollapsed);
    });

    test('expanded: down at over 1800 pt/s dismisses', () {
      expect(
        release(expanded + 30, velocity: 1801, startedExpanded: true),
        AttachSheetRelease.dismiss,
      );
    });

    test(
      'expanded: down at over 300 pt/s or past half the inset collapses',
      () {
        expect(
          release(expanded + 10, velocity: 301, startedExpanded: true),
          AttachSheetRelease.collapse,
        );
        const half = (collapsed - expanded) / 2;
        expect(
          release(expanded + half + 1, startedExpanded: true),
          AttachSheetRelease.collapse,
        );
        expect(
          release(expanded + 10, startedExpanded: true),
          AttachSheetRelease.holdExpanded,
        );
      },
    );

    test('settles on springs of damping 124, dismisses on 180', () {
      expect(
        ios.settleMotion(AttachSheetRelease.expand),
        const AttachSheetMotion.spring(
          SpringDescription(mass: 5, stiffness: 900, damping: 124),
        ),
      );
      expect(
        ios.settleMotion(AttachSheetRelease.dismiss),
        const AttachSheetMotion.spring(
          SpringDescription(mass: 5, stiffness: 900, damping: 180),
        ),
      );
      expect(
        ios.settleMotion(AttachSheetRelease.holdExpanded),
        const AttachSheetMotion.timed(
          MotionSpec(Duration(milliseconds: 300), Curves.easeInOut),
        ),
      );
    });
  });

  group('iOS regular width', () {
    test('a 390 card anchored to the attach button', () {
      final card = ios.cardFor(
        const Size(1024, 768),
        EdgeInsets.zero,
        anchor: const Rect.fromLTWH(20, 700, 44, 44),
      );
      // x = min(1024 - 390 - 28, 42 - 195 - 2) = -155, kept on screen at 28.
      // height = min(620, 768); y = min(768 - 620 - 0 - 54, 700 - 620) = 80.
      expect(card, const Rect.fromLTWH(28, 80, 390, 620));
    });

    test('none on a phone', () {
      expect(
        ios.cardFor(const Size(390, 844), EdgeInsets.zero, anchor: Rect.zero),
        isNull,
      );
      expect(
        android.cardFor(
          const Size(1024, 768),
          EdgeInsets.zero,
          anchor: Rect.zero,
        ),
        isNull,
      );
    });

    test('dims to 10 % behind the card', () {
      expect(ios.cardDimOpacity, 0.1);
    });
  });

  group('around the grid', () {
    test('the picture of a state, by the screen', () {
      final a = android.galleryStyle.state;
      final i = ios.galleryStyle.state;
      for (final (size, androidSide, iosSide) in const [
        (Size(390, 844), 110.0, 144.0),
        (Size(320, 568), 110.0, 112.0),
        (Size(844, 390), 110.0, 0.0),
        (Size(800, 1280), 0.0, 144.0),
      ]) {
        expect(a.pictureExtentFor(size), androidSide, reason: '$size');
        expect(i.pictureExtentFor(size), iosSide, reason: '$size');
      }
    });

    test("a state's words and buttons", () {
      final a = android.galleryStyle.state;
      expect((a.pictureGap, a.titleSize, a.titleGap), (15.0, 20.0, 7.0));
      expect((a.textSize, a.textWidth, a.buttonsGap), (14.0, 260.0, 14.0));
      expect((a.buttonHeight, a.buttonPadding, a.buttonGap), (44.0, 40.0, 8.0));
      final i = ios.galleryStyle.state;
      expect((i.pictureGap, i.titleSize, i.titleGap), (12.0, 17.0, 12.0));
      expect((i.textSize, i.buttonsGap), (15.0, 20.0));
      expect((i.buttonHeight, i.buttonWidth, i.buttonGap), (52.0, 248.0, 13.0));
      expect((i.cameraHeight, i.cameraTextSize), (44.0, 17.0));
    });

    test('a denied camera is a row on Android and a banner on iOS', () {
      final row = android.galleryStyle.cameraDeniedRow!;
      expect(
        (row.height, row.side, row.bottom, row.padding),
        (44.0, 10.0, 12.0, 28.0),
      );
      expect(ios.galleryStyle.cameraDeniedRow, isNull);
    });
  });

  group('forPlatform', () {
    test('Android and iOS are their own', () {
      expect(
        AttachSheetPolicy.forPlatform(TargetPlatform.android, isWeb: false),
        isA<AttachSheetPolicy$Android>(),
      );
      expect(
        AttachSheetPolicy.forPlatform(TargetPlatform.iOS, isWeb: false),
        isA<AttachSheetPolicy$IOS>(),
      );
    });

    test('macOS is a desktop with its own cursor on a held picture', () {
      ConfirmBoxStyle? styleOf(TargetPlatform platform, {bool isWeb = false}) =>
          AttachSheetPolicy.forPlatform(platform, isWeb: isWeb).confirmBox;
      final mac = styleOf(TargetPlatform.macOS);
      expect(mac?.group.heldCursor, SystemMouseCursors.grabbing);
      for (final platform in [TargetPlatform.windows, TargetPlatform.linux]) {
        final style = styleOf(platform);
        expect(style?.group.heldCursor, SystemMouseCursors.move);
        expect(style?.copyWith(group: mac?.group), mac);
      }
      expect(styleOf(TargetPlatform.macOS, isWeb: true), ConfirmBoxStyle.$Web);
    });
  });
}
