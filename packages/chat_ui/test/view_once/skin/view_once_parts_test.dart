/// The parts of a view-once message that burn down as it plays, on the
/// surface and drawn by a host's own bubble.
///
/// **Seam:** `ViewOnceMedia.over`, `ViewOnceControl`, `ViewOnceWaveform`,
/// `ViewOnceRing`, `ViewOnceRound`.
library;

import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/rendering.dart'
    show RenderClipRect, RenderBox, RenderObject;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform, SoundVerdict;

import 'view_once_skin_rig.dart';

void main() {
  Finder flame() => find.byType(ViewOnceFlame);
  Duration burnt(WidgetTester tester) {
    final paint = tester.widget<CustomPaint>(
      find.descendant(of: flame(), matching: find.byType(CustomPaint)),
    );
    return (paint.painter! as ViewOnceFlamePainter).into.value;
  }

  Finder glyph(ViewOnceSkinRig rig) => find.descendant(
    of: rig.message,
    matching: find.byType(MediaVoiceStatusGlyph),
  );

  for (final platform in [
    SoundPlatform.android,
    SoundPlatform.ios,
    SoundPlatform.desktop,
  ]) {
    testWidgets('${platform.name}: play gives way to a flame', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester, platform: platform);
      await rig.open();
      expect(flame(), findsOneWidget);
      expect(glyph(rig), findsNothing);
    });
  }

  testWidgets('the flame burns while the item plays', (tester) async {
    final rig = await ViewOnceSkinRig.pump(tester);
    await rig.open();
    final before = burnt(tester);
    await rig.run(const Duration(milliseconds: 500));
    expect((burnt(tester) - before).inMilliseconds, closeTo(500, 20));
  });

  for (final (platform, size, shift) in [
    (SoundPlatform.android, 30.8, 0.0),
    (SoundPlatform.ios, 32.0, -2.0),
    (SoundPlatform.desktop, 32.0, 0.0),
  ]) {
    testWidgets('${platform.name}: how large the flame is, and where', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(tester, platform: platform);
      await rig.open();
      final box = tester.getRect(flame());
      final disc = tester.getRect(find.byType(ViewOnceControl));
      expect(box.width, closeTo(size, 1e-3));
      expect(box.center.dx, closeTo(disc.center.dx, 1e-3));
      expect(box.center.dy - disc.center.dy, closeTo(shift, 1e-3));
    });
  }

  testWidgets('a host\'s icon stands in the flame\'s place', (tester) async {
    final rig = await ViewOnceSkinRig.pump(
      tester,
      style: const ViewOnceStyle(
        voice: ViewOnceVoiceLook(
          control: ViewOnceControlLook(glyph: ChromeIconId.flame),
        ),
      ),
    );
    await rig.open();
    expect(flame(), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.flame,
      ),
      findsOneWidget,
    );
  });

  testWidgets('the flame stands still where nothing moves', (tester) async {
    final rig = await ViewOnceSkinRig.pump(
      tester,
      speed: ChromeMotionSpeed.instant,
    );
    await rig.open();
    expect(burnt(tester), Duration.zero);
  });

  testWidgets('its way back ends in the row\'s own play glyph', (tester) async {
    final rig = await ViewOnceSkinRig.pump(tester, isIncoming: false);
    await rig.open();
    rig.once.once.close();
    await rig.run(const Duration(milliseconds: 280));
    expect(glyph(rig), findsOneWidget);
  });

  testWidgets('a held item shows play, and a press goes on with it', (
    tester,
  ) async {
    final rig = await ViewOnceSkinRig.pump(tester);
    await rig.open();
    rig.once.sound.give(const SoundVerdict.pause());
    await tester.pump();
    expect(glyph(rig), findsOneWidget);
    expect(flame(), findsNothing);
    rig.once.sound.give(const SoundVerdict.goOn(playing: false));
    await tester.tap(rig.message);
    await tester.pump();
    expect(rig.once.phase, ViewOncePhase.playing);
    expect(flame(), findsOneWidget);
  });

  for (final (platform, whole, later) in [
    (SoundPlatform.android, '00:10', '00:06'),
    (SoundPlatform.desktop, '0:10', '0:06'),
  ]) {
    testWidgets('${platform.name}: the time tells what is left', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(tester, platform: platform);
      Finder time(String text) =>
          find.descendant(of: rig.message, matching: find.text(text));
      await rig.open(settle: const Duration(milliseconds: 100));
      expect(time(whole), findsOneWidget);
      rig.once.engine.advance(const Duration(seconds: 4));
      await rig.run(const Duration(milliseconds: 100));
      expect(time(later), findsOneWidget);
    });
  }

  testWidgets('android: a second leaves the time as it begins', (tester) async {
    final rig = await ViewOnceSkinRig.pump(tester);
    await rig.open();
    rig.once.engine.advance(const Duration(milliseconds: 300));
    await rig.run(const Duration(milliseconds: 100));
    expect(
      find.descendant(of: rig.message, matching: find.text('00:09')),
      findsOneWidget,
    );
  });

  testWidgets('what was played is gone from the waveform', (tester) async {
    final rig = await ViewOnceSkinRig.pump(tester);
    await rig.open();
    final waveform = find.byType(ViewOnceWaveform);
    Rect clip() {
      final box = tester.renderObject<RenderClipRect>(
        find.descendant(of: waveform, matching: find.byType(ClipRect)).first,
      );
      return box.clipper!.getClip(box.size);
    }

    final width = tester.getSize(waveform).width;
    expect(clip().width, closeTo(width, 0.5));
    rig.once.engine.advance(const Duration(seconds: 4));
    await rig.run(const Duration(milliseconds: 100));
    expect(clip().left, 0);
    expect(clip().width, closeTo(width * 0.6, 0.5));
  });

  testWidgets('a style that drains nothing leaves the host\'s waveform and '
      'control', (tester) async {
    final rig = await ViewOnceSkinRig.pump(
      tester,
      style: const ViewOnceStyle(
        voice: ViewOnceVoiceLook(drains: false, control: null),
      ),
    );
    await rig.open();
    expect(find.byType(ViewOnceWaveform), findsNothing);
    expect(find.byType(ViewOnceControl), findsNothing);
  });

  RenderObject ringOf(WidgetTester tester) => tester.renderObject(
    find
        .descendant(
          of: find.byType(ViewOnceRing),
          matching: find.byType(CustomPaint),
        )
        .first,
  );

  testWidgets('android: a voice\'s ring ends flat', (tester) async {
    final rig = await ViewOnceSkinRig.pump(tester);
    await rig.open();
    expect(ringOf(tester), paints..arc(strokeCap: StrokeCap.butt));
  });

  for (final (platform, cap) in [
    (SoundPlatform.android, StrokeCap.butt),
    (SoundPlatform.ios, StrokeCap.round),
    (SoundPlatform.desktop, StrokeCap.round),
  ]) {
    for (final part in [ViewOnceWaveform, ViewOnceRing]) {
      testWidgets('${platform.name}: the sparks of a $part are '
          '${cap == StrokeCap.butt ? 'squares' : 'dots'}', (tester) async {
        final rig = await ViewOnceSkinRig.pump(tester, platform: platform);
        await rig.open();
        rig.once.engine.advance(const Duration(seconds: 4));
        await rig.run(const Duration(milliseconds: 200));
        final caps = <StrokeCap>{};
        final burn = find.descendant(
          of: find.byType(part),
          matching: find.byType(ViewOnceBurn),
        );
        expect(
          tester.renderObject(burn),
          paints..everything((method, arguments) {
            if (method == #drawRawPoints) {
              caps.add((arguments.last as Paint).strokeCap);
            }
            return true;
          }),
        );
        expect(caps, {cap});
      });
    }
  }

  testWidgets('android: a voice\'s sparks stay on its disc', (tester) async {
    final rig = await ViewOnceSkinRig.pump(tester);
    await rig.open();
    final box = ringOf(tester) as RenderBox;
    expect(box, paints..clipRect(rect: (Offset.zero & box.size).inflate(1)));
  });

  testWidgets('android: a round video\'s sparks stay in its box', (
    tester,
  ) async {
    final rig = await ViewOnceSkinRig.pump(tester, isRound: true, top: 400);
    await rig.open();
    final box = ringOf(tester) as RenderBox;
    expect(box, paints..clipRect(rect: Offset.zero & box.size));
  });

  test('a ring empties against the clock, down to its top', () {
    const look = ViewOnceRingLook(inset: 7);
    final whole = ViewOnceRing.arcOf(const Size(100, 100), look, 0);
    expect(whole.circle.width, 86);
    expect(whole.start, -math.pi / 2);
    expect(whole.sweep, -2 * math.pi);
    expect(
      ViewOnceRing.arcOf(const Size(100, 100), look, 0.75).sweep,
      closeTo(-math.pi / 2, 1e-9),
    );
  });

  testWidgets('no frames are drawn for a held item, nor sparks without '
      'motion', (tester) async {
    final rig = await ViewOnceSkinRig.pump(
      tester,
      speed: ChromeMotionSpeed.instant,
    );
    await rig.open();
    await rig.run(const Duration(seconds: 4));
    rig.once.sound.give(const SoundVerdict.pause());
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(rig.once.phase, ViewOncePhase.held);
  });

  testWidgets('ios: the round video\'s picture comes over the still one with '
      'its first frame', (tester) async {
    final rig = await ViewOnceSkinRig.pump(
      tester,
      platform: SoundPlatform.ios,
      isRound: true,
      top: 400,
    );
    await rig.open();
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: find.byType(ViewOnceRound),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity,
      1,
    );
    expect(find.byType(Texture), findsOneWidget);
  });

  group('android: the round video\'s row picture', () {
    // The hole's width, as a share of the circle's; null once it is gone.
    double? hole(WidgetTester tester) {
      final cover = find.byType(ViewOnceRoundCover);
      return cover.evaluate().isEmpty
          ? null
          : tester.widget<ViewOnceRoundCover>(cover).hole;
    }

    testWidgets('opens from its middle, and is gone', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester, isRound: true, top: 400);
      await rig.open(settle: Duration.zero);
      final wide = <double>[];
      for (var i = 0; i < 20; i++) {
        if (hole(tester) case final at?) wide.add(at);
        await rig.run(const Duration(milliseconds: 16));
      }
      expect(wide.first, lessThan(0.3));
      expect(wide, [...wide]..sort());
      expect(wide.last, greaterThan(0.8));
      await rig.run(const Duration(seconds: 1));
      expect(hole(tester), isNull);
      expect(find.byType(Texture), findsOneWidget);
    });

    testWidgets('comes back over the moving one on the way to the row', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(
        tester,
        isRound: true,
        isIncoming: false,
        top: 400,
      );
      await rig.open();
      await tester.tap(find.byKey(ViewOnceSurface.closeKey));
      await rig.run(const Duration(milliseconds: 100));
      expect(hole(tester), lessThan(1));
    });

    testWidgets('a hole over no picture yet is dark', (tester) async {
      final rig = await ViewOnceSkinRig.pump(
        tester,
        isRound: true,
        top: 400,
        autoFirstFrame: false,
      );
      await rig.open();
      expect(find.byType(Texture), findsNothing);
      expect(hole(tester), isNull);
      expect(
        find.descendant(
          of: find.byType(ViewOnceRound),
          matching: find.byWidgetPredicate(
            (it) => it is ColoredBox && it.color == const Color(0xFF000000),
          ),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('android: a round video has what is left of it at its lower '
      'start and when it was sent at its end', (tester) async {
    final rig = await ViewOnceSkinRig.pump(
      tester,
      isRound: true,
      top: 400,
      timeLabel: '21:00',
    );
    await rig.open();
    final circle = tester.getRect(find.byType(ViewOnceRound));
    final left = tester.getRect(find.byType(MediaRoundClock));
    final sent = tester.getRect(find.byKey(ViewOnceRoundLine.sentKey));
    expect(left.left, moreOrLessEquals(circle.left, epsilon: 0.01));
    expect(sent.right, moreOrLessEquals(circle.right, epsilon: 0.01));
    for (final pill in [left, sent]) {
      expect(pill.height, 17);
      expect(circle.bottom - pill.bottom, moreOrLessEquals(5.5, epsilon: 0.01));
    }
    expect(find.text('00:10'), findsOneWidget);
    expect(find.text('21:00'), findsOneWidget);
    // The bars have taken the dot's place.
    expect(
      tester.widget<MediaRoundClock>(find.byType(MediaRoundClock)).motion.value,
      isA<MediaRoundMotion>().having((it) => it.bars, 'bars', 1),
    );
    rig.once.engine.advance(const Duration(milliseconds: 1300));
    await rig.run(const Duration(milliseconds: 100));
    expect(find.text('00:08'), findsOneWidget);
  });

  testWidgets('a round video sent at no told time has only what is left', (
    tester,
  ) async {
    final rig = await ViewOnceSkinRig.pump(tester, isRound: true, top: 400);
    await rig.open();
    expect(find.byType(MediaRoundClock), findsOneWidget);
    expect(find.byKey(ViewOnceRoundLine.sentKey), findsNothing);
  });

  for (final platform in [SoundPlatform.ios, SoundPlatform.desktop]) {
    testWidgets('${platform.name}: a round video has no line', (tester) async {
      final rig = await ViewOnceSkinRig.pump(
        tester,
        platform: platform,
        isRound: true,
        top: 400,
        timeLabel: '21:00',
      );
      await rig.open();
      expect(find.byType(ViewOnceRoundLine), findsNothing);
    });
  }
}
