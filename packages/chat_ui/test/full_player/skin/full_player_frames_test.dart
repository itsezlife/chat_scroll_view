import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart' show PlayerTimeRange;

void main() {
  group('the block of controls', () {
    Map<FullPlayerPart, Rect> at(
      FullPlayerStyle style, {
      double width = 360,
      bool hasCover = true,
      double totalWidth = 30,
      TextDirection direction = TextDirection.ltr,
    }) => FullPlayerControlsFrame.at(
      style.controls,
      width: width,
      hasCover: hasCover,
      totalWidth: totalWidth,
      direction: direction,
    ).rects;

    test('Android: the cover is at the end and the text goes up to it', () {
      final rects = at(FullPlayerStyle.android);
      expect(rects[FullPlayerPart.cover], const Rect.fromLTWH(296, 20, 44, 44));
      expect(rects[FullPlayerPart.title], const Rect.fromLTRB(20, 22, 296, 44));
      expect(
        rects[FullPlayerPart.second],
        const Rect.fromLTRB(20, 49, 296, 66),
      );
      final bare = at(FullPlayerStyle.android, hasCover: false);
      expect(bare, isNot(contains(FullPlayerPart.cover)));
      expect(bare[FullPlayerPart.title]!.right, 340);
    });

    test('Android: the line, its times and the speed button', () {
      final rects = at(FullPlayerStyle.android);
      expect(rects[FullPlayerPart.line], const Rect.fromLTRB(5, 67, 355, 111));
      expect(rects[FullPlayerPart.elapsed]!.topLeft, const Offset(20, 96));
      expect(
        rects[FullPlayerPart.total],
        const Rect.fromLTRB(310, 96, 340, 112),
      );
      expect(rects[FullPlayerPart.speed], const Rect.fromLTWH(270, 86, 36, 36));
    });

    test('Android: five buttons, as far from each other', () {
      final rects = at(FullPlayerStyle.android);
      // (360 - (8 + 5 * 48)) / 4 = 28 between two of them.
      expect(
        [
          for (final part in const [
            FullPlayerPart.modes,
            FullPlayerPart.previous,
            FullPlayerPart.toggle,
            FullPlayerPart.next,
            FullPlayerPart.actions,
          ])
            rects[part]!.left,
        ],
        [4, 80, 156, 232, 308],
      );
      expect(
        rects[FullPlayerPart.toggle],
        const Rect.fromLTWH(156, 120, 48, 48),
      );
    });

    test('iOS: the cover at the start, the action at the end', () {
      final rects = at(FullPlayerStyle.ios, width: 390, hasCover: false);
      expect(rects[FullPlayerPart.cover], const Rect.fromLTWH(16, 18, 46, 46));
      expect(rects[FullPlayerPart.title], const Rect.fromLTRB(73, 21, 338, 42));
      expect(
        rects[FullPlayerPart.actions],
        const Rect.fromLTWH(340, 21, 42, 42),
      );
      expect(rects[FullPlayerPart.line], const Rect.fromLTRB(25, 71, 365, 89));
    });

    test('iOS: three buttons in the middle, one at each side', () {
      final rects = at(FullPlayerStyle.ios, width: 390);
      // The band is 390 - 2 * 76 = 238 wide.
      expect(rects[FullPlayerPart.order], const Rect.fromLTWH(4, 113, 64, 64));
      expect(rects[FullPlayerPart.previous]!.left, 76);
      expect(rects[FullPlayerPart.toggle]!.left, 163);
      expect(rects[FullPlayerPart.next]!.left, 250);
      expect(rects[FullPlayerPart.repeat]!.left, 322);
      final wide = at(FullPlayerStyle.ios, width: 600);
      // The band stops at 320.
      expect(wide[FullPlayerPart.previous]!.left, 140);
      expect(wide[FullPlayerPart.next]!.right, 460);
    });

    test('a head that mirrors does so from the right, the line never', () {
      const style = FullPlayerStyle.ios;
      final mirrored = style.copyWith(
        controls: style.controls.copyWith(
          head: style.controls.head.copyWith(mirrors: true),
        ),
      );
      final rects = at(mirrored, width: 390, direction: TextDirection.rtl);
      expect(rects[FullPlayerPart.cover]!.right, 390 - 16);
      expect(rects[FullPlayerPart.actions]!.left, 8);
      expect(rects[FullPlayerPart.previous]!.left, 76);
      expect(
        at(style, width: 390, direction: TextDirection.rtl),
        at(style, width: 390),
      );
    });
  });

  group('the line', () {
    const size = Size(350, 44);
    FullPlayerLineFrame at(
      double progress, {
      double held = 0,
      double jump = 1,
      double from = 0,
      List<PlayerTimeRange> buffered = const [],
      FullPlayerLineSpec spec = const FullPlayerLineSpec(),
    }) => FullPlayerLineFrame.at(
      spec,
      size,
      progress: progress,
      held: held,
      jump: jump,
      from: from,
      buffered: buffered,
      duration: const Duration(seconds: 100),
    );

    test('is 16 from its room, 4 thick, and goes up to the knob', () {
      final frame = at(0.5);
      expect(frame.track, const Rect.fromLTRB(16, 20, 334, 24));
      expect(frame.played, const Rect.fromLTRB(16, 20, 175, 24));
      expect(frame.knobs, [(at: const Offset(175, 22), radius: 6.0)]);
      expect(frame.halo, 0);
    });

    test('its knob grows under a finger, with a press around it', () {
      expect(at(0, held: 0.5).knobs.single.radius, 7);
      expect(at(0, held: 1).knobs.single, (
        at: const Offset(16, 22),
        radius: 8.0,
      ));
      expect(at(0, held: 1).halo, 16);
    });

    test('the knob of another track vanishes here and grows there', () {
      final gone = const Cubic(0.55, 0.085, 0.68, 0.53).transform(0.5);
      final come = const Cubic(0.25, 0.46, 0.45, 0.94).transform(1 / 6);
      final early = at(0, from: 1, jump: 1 / 6);
      expect(early.knobs.first.at.dx, 334);
      expect(early.knobs.first.radius, closeTo(6 * (1 - gone), 1e-9));
      expect(early.knobs.last.at.dx, 16);
      expect(early.knobs.last.radius, closeTo(6 * come, 1e-9));
      expect(at(0, from: 1, jump: 0.5).knobs, hasLength(1));
    });

    test('what is buffered lies along it', () {
      final frame = at(
        0,
        buffered: [
          PlayerTimeRange(
            const Duration(seconds: 25),
            const Duration(seconds: 50),
          ),
        ],
      );
      expect(frame.buffered.single, const Rect.fromLTRB(95.5, 20, 175, 24));
    });

    test('one without a knob', () {
      final frame = FullPlayerLineFrame.at(
        FullPlayerStyle.ios.controls.line,
        const Size(340, 18),
        progress: 0.25,
      );
      expect(frame.track, const Rect.fromLTRB(0, 9.5, 340, 16.5));
      expect(frame.played.right, 85);
      expect(frame.knobs, isEmpty);
    });
  });

  group('the sheet', () {
    const size = Size(360, 800);
    FullPlayerSheetFrame at(
      double listTop, {
      FullPlayerStyle style = FullPlayerStyle.android,
      double rest = 300,
    }) => FullPlayerSheetFrame.at(
      style.sheet,
      size,
      statusBar: 24,
      listTop: listTop,
      rest: rest,
    );

    test('stands 24 above its first row', () {
      final frame = at(300);
      // The list begins under the bar: 24 + 56 + 300.
      expect(frame.top, 380 - 24);
      expect(frame.radius, 24);
      expect(frame.handle, 1);
      expect(frame.isPinned, isFalse);
    });

    test('goes up to the edge over the last 17, losing its corners', () {
      // 24 + 56 - 24 + 24: the corner touches the bar.
      expect(at(24).top, 80);
      expect(at(24).radius, 24);
      // Half of the way of 17: 24 - 8.5.
      final half = at(15.5);
      expect(half.radius, 12);
      expect(half.handle, 0.5);
      expect(half.top, 56 + 15.5 - 24 - 39 / 2 + 24 / 2);
      expect(at(7).top, 0);
      expect(at(7).radius, 0);
      expect(at(-500), at(7));
    });

    test('its bar shows from 12 on', () {
      expect(at(12.5).isPinned, isFalse);
      expect(at(12).isPinned, isTrue);
      expect(at(-40).isPinned, isTrue);
    });

    test('iOS: floats 6 off the edges until it is scrolled by its head', () {
      final rest = at(300, style: FullPlayerStyle.ios);
      expect(rest.top, 324);
      expect(rest.scale, closeTo(348 / 360, 1e-9));
      // The page's lower edge is 6 above the screen's.
      final lower = 400 + 400 * rest.scale + rest.drop;
      expect(lower, closeTo(794, 1e-9));
      final half = at(300 - 19, style: FullPlayerStyle.ios);
      expect(half.scale, closeTo(1 - 6 / 360, 1e-9));
      final full = at(300 - 38, style: FullPlayerStyle.ios);
      expect((full.scale, full.drop), (1, 0));
      expect(at(-80, style: FullPlayerStyle.ios).top, 24);
      expect(rest.isPinned, isFalse);
    });
  });

  group('how far down the list begins', () {
    double of(FullPlayerRestRule rule, int rows, {double height = 800}) =>
        rule.of(
          height: height,
          viewport: height - 80 - 179,
          controls: 179,
          rows: rows,
          extent: 56,
        );

    test('a list that fits leaves the rest above it', () {
      // 800 - (179 + 11 + 9 * 56) + 8.
      expect(of(const FullPlayerRest$ByShare(), 9), 114);
    });

    test('a longer one begins at three tenths', () {
      expect(of(const FullPlayerRest$ByShare(), 40), closeTo(248, 1e-9));
    });

    test('and never leaves less of it than 150', () {
      expect(of(const FullPlayerRest$ByShare(), 2), 800 - 329);
      expect(of(const FullPlayerRest$ByShare(), 2, height: 300), 0);
    });

    test('by rows: so many are seen', () {
      expect(of(const FullPlayerRest$ByRows(3.5), 40), 541 - 196);
      expect(of(const FullPlayerRest$ByRows(3.5), 40, height: 400), 0);
    });
  });

  group('the cover', () {
    const motion = FullPlayerCoverSwitch();
    test('the old one shrinks away, then the new one grows', () {
      FullPlayerCoverSwitchFrame at(int ms) => FullPlayerCoverSwitchFrame.at(
        motion,
        Duration(microseconds: (ms * 1000).round()),
      );
      final start = at(0);
      expect((start.oldScale, start.oldAlpha, start.newAlpha), (1, 1, 0));
      final mid = at(125);
      expect(mid.oldAlpha, 0);
      expect((mid.newScale, mid.newAlpha), (0.8, 0));
      final end = at(250);
      expect((end.newScale, end.newAlpha), (1, 1));
      final early = FullPlayerCoverSwitchFrame.at(
        motion,
        const Duration(microseconds: 20000),
      );
      expect(early.oldAlpha, 1);
      expect(early.oldScale, inExclusiveRange(0.8, 1));
    });

    const size = Size(360, 800);
    const small = Rect.fromLTWH(296, 641, 44, 44);
    test('large: 30 from the sides, out of nine tenths of itself', () {
      FullPlayerCoverFrame at(double t) => FullPlayerCoverFrame.at(
        const FullPlayerCoverSpec(),
        size,
        t: t,
        small: small,
        smallRadius: 4,
      );
      expect(at(1).rect, const Rect.fromLTWH(30, 250, 300, 300));
      expect((at(1).radius, at(1).alpha, at(1).blur), (8, 1, 20));
      expect(at(0).rect, const Rect.fromLTWH(45, 265, 270, 270));
      expect((at(0).alpha, at(0).blur), (0, 0));
    });

    test('large: or out of the small one', () {
      FullPlayerCoverFrame at(double t) => FullPlayerCoverFrame.at(
        FullPlayerStyle.ios.sheet.cover,
        const Size(500, 800),
        t: t,
        small: small,
        smallRadius: 10,
      );
      expect((at(0).rect, at(0).radius, at(0).alpha), (small, 10, 1));
      // Never larger than 360.
      expect(at(1).rect, const Rect.fromLTWH(70, 220, 360, 360));
      expect(at(1).radius, 4);
    });
  });
}
