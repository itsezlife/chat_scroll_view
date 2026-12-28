/// V-42, P-55: the floating round video as it is seen and touched.
library;

import 'dart:math' as math;

import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/floating_media_policy.dart';
import 'package:chat_ui/src/floating/floating_media_state.dart';
import 'package:chat_ui/src/floating/skin/floating_media_host.dart';
import 'package:chat_ui/src/floating/skin/floating_media_motion.dart';
import 'package:chat_ui/src/floating/skin/floating_media_passage.dart';
import 'package:chat_ui/src/floating/skin/floating_round.dart';
import 'package:chat_ui/src/floating/skin/floating_round_parts.dart';
import 'package:chat_ui/src/floating/skin/floating_round_style.dart';
import 'package:chat_ui/src/floating/skin/floating_round_surface.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

import 'floating_round_rig.dart';

void main() {
  testWidgets('V-42: it is where and as large as the platform has it', (
    tester,
  ) async {
    for (final MapEntry(key: platform, value: rect) in const {
      SoundPlatform.android: Rect.fromLTWH(400 - 19 - 120, 115, 120, 120),
      SoundPlatform.ios: Rect.fromLTWH(400 - 4 - 150, 88, 150, 150),
      SoundPlatform.desktop: Rect.fromLTWH(400 - 12 - 128, 52, 128, 128),
    }.entries) {
      final rig = await FloatingRoundRig.pump(tester, platform: platform);
      await rig.run(400);
      expect(rig.rect, rect, reason: '$platform');
      expect(rig.opacity, 1);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('V-42: there is none where the platform has none', (
    tester,
  ) async {
    final rig = await FloatingRoundRig.pump(
      tester,
      platform: SoundPlatform.web,
      style: FloatingRoundStyle.desktop,
    );
    await rig.run(400);
    expect(rig.isThere, isFalse);
  });

  group('comes and goes', () {
    testWidgets('V-42: growing in its place, and back in the same', (
      tester,
    ) async {
      final rig = await FloatingRoundRig.pump(tester);
      const middle = Offset(321, 175);
      expect(rig.rect.width, moreOrLessEquals(12, epsilon: .1));
      expect(rig.opacity, 0);
      await tester.pump(const Duration(milliseconds: 125));
      final half = const Cubic(.25, .1, .25, 1).transform(.5);
      expect(rig.opacity, moreOrLessEquals(half, epsilon: .001));
      expect(rig.rect.width, moreOrLessEquals(120 * (.1 + .9 * half)));
      expect(rig.rect.center, within(distance: .001, from: middle));
      await rig.run(200);
      expect(rig.rect.width, 120);
      rig.rowShows(shows: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      expect(rig.opacity, moreOrLessEquals(1 - half, epsilon: .001));
      expect(rig.rect.center, within(distance: .001, from: middle));
      await rig.run(200);
      expect(rig.isThere, isFalse);
      expect(rig.player.voice.state.value.isOn, isTrue);
    });

    testWidgets('V-42: turned back on its way it goes on from where it is', (
      tester,
    ) async {
      final rig = await FloatingRoundRig.pump(tester);
      await tester.pump(const Duration(milliseconds: 100));
      final was = rig.opacity;
      rig.rowShows(shows: true);
      await tester.pump();
      expect(rig.opacity, moreOrLessEquals(was, epsilon: .001));
      await tester.pump(const Duration(milliseconds: 60));
      final then = rig.opacity;
      expect(then, lessThan(was));
      rig.rowShows(shows: false);
      await tester.pump();
      expect(rig.opacity, moreOrLessEquals(then, epsilon: .001));
      await rig.run(300);
      expect(rig.opacity, 1);
    });

    testWidgets('V-42: on iOS and the desktop from past the edge', (
      tester,
    ) async {
      for (final platform in [SoundPlatform.ios, SoundPlatform.desktop]) {
        final rig = await FloatingRoundRig.pump(tester, platform: platform);
        final start = rig.rect;
        expect(
          platform == SoundPlatform.ios ? start.left : start.right,
          platform == SoundPlatform.ios
              ? greaterThanOrEqualTo(400)
              : greaterThan(400),
        );
        await rig.run(320);
        expect(rig.rect.right, lessThan(400));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('V-42: in flight it leaves the row with no jump, and lands on '
        'where the row is now', (tester) async {
      final rig = await FloatingRoundRig.pump(
        tester,
        plays: false,
        style: FloatingRoundStyle.android.copyWith(
          motion: FloatingMediaMotion.android.copyWith(
            passage: const FloatingMediaPassage$Flight(),
          ),
        ),
      );
      const row = Rect.fromLTWH(60, 420, 240, 240);
      rig.rowShows(shows: true, rect: row);
      await rig.play();
      expect(rig.isThere, isFalse);
      rig.rowShows(shows: false);
      await tester.pump();
      expect(rig.rect, rectMoreOrLessEquals(row, epsilon: .01));
      expect(rig.opacity, 1);
      await rig.run(300);
      expect(rig.rect.width, 120);
      final now = row.translate(0, -100);
      rig.rowShows(shows: true, rect: now);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 249));
      expect(rig.rect, rectMoreOrLessEquals(now, epsilon: 2));
    });

    testWidgets('V-42: while a round is recorded it is not there to see or '
        'touch, and plays on', (tester) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      final at = rig.rect.center;
      rig.recording.value = true;
      await rig.run(200);
      expect(rig.opacity, 0);
      expect(rig.rect.width, moreOrLessEquals(96, epsilon: .01));
      await tester.tapAt(at);
      expect(rig.appTaps, 1);
      expect(rig.player.voice.state.value.isOn, isTrue);
      rig.recording.value = false;
      await rig.run(200);
      expect(rig.opacity, 1);
      expect(rig.rect.width, 120);
    });

    testWidgets('one that is hidden as it starts comes in once it shows', (
      tester,
    ) async {
      final rig = await FloatingRoundRig.pump(tester, plays: false);
      rig.recording.value = true;
      await rig.play();
      expect(rig.isThere, isFalse);
      rig.recording.value = false;
      await tester.pump();
      expect(rig.opacity, 0);
      await rig.run(300);
      expect(rig.opacity, 1);
    });

    testWidgets('without motion it is there and gone at once', (tester) async {
      final rig = await FloatingRoundRig.pump(
        tester,
        speed: ChromeMotionSpeed.instant,
      );
      expect(rig.opacity, 1);
      final drag = await tester.startGesture(rig.rect.center);
      await drag.moveBy(const Offset(0, 40));
      await drag.moveBy(const Offset(-200, 100));
      await drag.up();
      await tester.pump();
      expect(rig.rect.left, 19);
      rig.rowShows(shows: true);
      await tester.pump();
      await tester.pump();
      expect(rig.isThere, isFalse);
    });
  });

  group('under the finger', () {
    // Past the slop, so that it follows from here on.
    Future<TestGesture> grab(WidgetTester tester, FloatingRoundRig rig) async {
      final drag = await tester.startGesture(rig.rect.center);
      await drag.moveBy(const Offset(0, 40));
      await tester.pump();
      return drag;
    }

    testWidgets('P-55: it follows the finger, fades past the side and is '
        'back when let go', (tester) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      final drag = await grab(tester, rig);
      final held = rig.rect;
      await drag.moveBy(const Offset(-60, 30));
      await tester.pump();
      expect(rig.rect, held.shift(const Offset(-60, 30)));
      expect(rig.opacity, 1);
      await drag.moveBy(Offset(400 + 28 - 3 - rig.rect.right, 0));
      await tester.pump(const Duration(seconds: 1));
      expect(rig.rect.right, 400 + 25);
      final past = rig.opacity;
      expect(past, moreOrLessEquals(1 - 28 / 63 * .5, epsilon: .001));
      await drag.up();
      await tester.pump();
      expect(rig.opacity, moreOrLessEquals(past, epsilon: .01));
      await rig.run(150);
      expect(rig.opacity, 1);
      await rig.run(600);
      expect(rig.rect.right, 400 - 19);
      expect(rig.rect.top, held.top + 30);
      expect(rig.player.voice.state.value.item, FloatingRoundRig.item);
    });

    testWidgets('P-55: let go it swings past its place once', (tester) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      final drag = await grab(tester, rig);
      await drag.moveBy(const Offset(-130, 0));
      await tester.pump(const Duration(seconds: 1));
      final from = rig.rect.left;
      await drag.up();
      await tester.pump();
      var least = from;
      for (var ms = 0; ms < 700; ms += 8) {
        await tester.pump(const Duration(milliseconds: 8));
        if (rig.rect.left < least) least = rig.rect.left;
      }
      expect(rig.rect.left, 19);
      expect(19 - least, moreOrLessEquals((from - 19) * .028, epsilon: .3));
    });

    testWidgets('P-55: flung it goes on at the speed of the finger, to the '
        'other side', (tester) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      await tester.flingFrom(rig.rect.center, const Offset(-80, 0), 2000);
      await tester.pump();
      final from = rig.rect.left;
      await tester.pump(const Duration(milliseconds: 16));
      // Without the speed the spring alone goes a tenth of this.
      expect(from - rig.rect.left, greaterThan(20));
      await rig.run(900);
      expect(rig.rect.left, 19);
    });

    testWidgets('P-55: a window that changes its size moves it on the same '
        'spring', (tester) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      tester.view.physicalSize = const Size(600, 800);
      await tester.pump();
      expect(rig.rect.right, 381);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 60));
      expect(rig.rect.right, inExclusiveRange(390, 575));
      await rig.run(900);
      expect(rig.rect.right, 581);
    });

    testWidgets('P-55: grabbed on its way it stays under the finger', (
      tester,
    ) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      final drag = await grab(tester, rig);
      await drag.moveBy(const Offset(-120, 200));
      await tester.pump(const Duration(seconds: 1));
      await drag.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final again = await tester.startGesture(rig.rect.center);
      await again.moveBy(const Offset(0, 30));
      await tester.pump();
      final held = rig.rect;
      await tester.pump(const Duration(milliseconds: 300));
      expect(rig.rect, held);
      await again.up();
      await rig.run(800);
      expect(rig.rect.right, 381);
    });

    testWidgets('P-55: thrown past the side it flies out, fading, and its '
        'item ends', (tester) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      await tester.flingFrom(rig.rect.center, const Offset(90, 0), 2500);
      await tester.pump();
      expect(rig.float.value, isA<FloatingMediaState$Dismissing>());
      expect(rig.player.voice.state.value.item, isNotNull);
      final at = rig.rect.left;
      final seen = rig.opacity;
      await tester.pump(const Duration(milliseconds: 75));
      expect(rig.rect.left, greaterThan(at));
      expect(rig.opacity, lessThan(seen));
      await rig.run(100);
      expect(rig.isThere, isFalse);
      expect(rig.player.voice.state.value.item, isNull);
    });

    testWidgets('P-55: on the desktop it rests in the nearest corner of what '
        'its screens report', (tester) async {
      final rig = await FloatingRoundRig.pump(
        tester,
        platform: SoundPlatform.desktop,
      );
      rig.areas.report(
        1,
        const FloatingMediaArea(
          id: 'chat',
          rect: Rect.fromLTRB(100, 60, 400, 700),
          isMain: true,
        ),
      );
      await rig.run(600);
      expect(rig.rect.topRight, const Offset(400 - 12, 60 + 12));
      final drag = await grab(tester, rig);
      await drag.moveBy(const Offset(-120, 450));
      await tester.pump(const Duration(seconds: 1));
      await drag.up();
      await rig.run(300);
      expect(rig.rect.bottomLeft, const Offset(112, 700 - 12));
      rig.areas.report(
        1,
        const FloatingMediaArea(
          id: 'chat',
          rect: Rect.fromLTRB(100, 60, 400, 500),
          isMain: true,
        ),
      );
      await rig.run(300);
      expect(rig.rect.bottomLeft, const Offset(112, 500 - 12));
    });

    testWidgets('P-55: on iOS it makes way for the keyboard, on Android it '
        'does not', (tester) async {
      for (final (platform, bottom) in [
        (SoundPlatform.ios, 800 - 300 - 52.0),
        (SoundPlatform.android, null),
      ]) {
        final rig = await FloatingRoundRig.pump(tester, platform: platform);
        await rig.run(320);
        final drag = await grab(tester, rig);
        await drag.moveBy(const Offset(0, 500));
        await tester.pump(const Duration(seconds: 1));
        await drag.up();
        await rig.run(900);
        final low = rig.rect.bottom;
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await rig.run(900);
        expect(rig.rect.bottom, bottom ?? low, reason: '$platform');
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('tapped', () {
    testWidgets('P-55: it pauses and plays, once a tap in a burst', (
      tester,
    ) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      bool isOn() => rig.player.voice.state.value.isOn;
      await tester.tap(rig.circle);
      expect(isOn(), isFalse);
      for (var tap = 0; tap < 7; tap++) {
        await tester.tap(rig.circle);
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(isOn(), isTrue);
      expect(rig.appTaps, 0);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('P-55: on the desktop a double tap shows the message, and '
        'a burst of them once', (tester) async {
      final rig = await FloatingRoundRig.pump(
        tester,
        platform: SoundPlatform.desktop,
      );
      await rig.run(300);
      for (var tap = 0; tap < 8; tap++) {
        await tester.tap(rig.circle);
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(rig.revealed, [FloatingRoundRig.item]);
      expect(rig.player.voice.state.value.isOn, isTrue);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(rig.circle);
      expect(rig.player.voice.state.value.isOn, isFalse);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('outside its circle the app is touched', (tester) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      await tester.tapAt(rig.rect.topLeft + const Offset(4, 4));
      expect(rig.appTaps, 1);
      await tester.tapAt(const Offset(50, 700));
      expect(rig.appTaps, 2);
      expect(rig.player.voice.state.value.isOn, isTrue);
    });

    testWidgets('a screen reader names it, plays it and throws it out', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      final label = ChromeStringsPresets.english.playerControls!.pause;
      expect(find.bySemanticsLabel(label), findsOneWidget);
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      node.owner!.performAction(node.id, SemanticsAction.dismiss);
      await rig.run(300);
      expect(rig.isThere, isFalse);
      expect(rig.player.voice.state.value.item, isNull);
      semantics.dispose();
    });
  });

  group('over the app', () {
    testWidgets('V-42: it stays in its place while screens come and go', (
      tester,
    ) async {
      final rig = await FloatingRoundRig.pump(tester);
      await rig.run(300);
      final at = rig.rect;
      final element = rig.circle.evaluate().single;
      rig.navigator.currentState!
          .push<void>(MaterialPageRoute(builder: (_) => const Scaffold()))
          .ignore();
      for (var frame = 0; frame < 30; frame++) {
        await rig.run(16);
        expect(rig.rect, at);
      }
      rig.navigator.currentState!.pop();
      await rig.run(500);
      expect(rig.rect, at);
      expect(rig.circle.evaluate().single, same(element));
    });

    testWidgets('its words have the chrome face', (tester) async {
      final rig = await FloatingRoundRig.pump(
        tester,
        parts: FloatingRoundParts(
          surface: (context, view) => const Text('round'),
        ),
      );
      await rig.run(300);
      expectChromeText(tester);
    });

    testWidgets('a paused one follows a position that is moved elsewhere', (
      tester,
    ) async {
      double? drawn;
      final rig = await FloatingRoundRig.pump(
        tester,
        parts: FloatingRoundParts(
          ring: (context, view) => ListenableBuilder(
            listenable: view.clock,
            builder: (context, _) {
              drawn = view.controller.progress;
              return const SizedBox();
            },
          ),
        ),
      );
      rig.player.voice.pause();
      await tester.pumpAndSettle();
      expect(drawn, 0);
      rig.player.voice.seekTo(FloatingRoundRig.item.duration! * .5);
      await tester.pump();
      expect(drawn, .5);
    });

    testWidgets('V-42: with two windows it is in the last active one, there '
        'at once', (tester) async {
      final rig = await FloatingRoundRig.pump(tester);
      rig.float
        ..attach('one')
        ..attach('two');
      Widget window(String name) => Expanded(
        child: FloatingMediaHost(
          floats: [
            FloatingRound(
              key: ValueKey(name),
              controller: rig.float,
              style: FloatingRoundStyle.android,
              window: name,
            ),
          ],
          child: const SizedBox.expand(),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ChromeStringsScope(
            strings: ChromeStringsPresets.english,
            child: ChromeThemeScope.data(
              data: ChromeThemeData.fromPalette(const ChromePalette.light()),
              child: ChromeMotionScope(
                speed: ChromeMotionSpeed.normal,
                child: Column(children: [window('one'), window('two')]),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      Finder within(String name) =>
          find.descendant(of: find.byKey(ValueKey(name)), matching: rig.circle);
      expect(within('one'), findsOneWidget);
      expect(within('two'), findsNothing);
      rig.float.activate('two');
      await tester.pump();
      expect(within('one'), findsNothing);
      expect(within('two'), findsOneWidget);
      expect(rig.opacity, 1);
    });
  });

  testWidgets('P-55: its ring runs from the top, clockwise, with nothing '
      'under it, and follows the item', (tester) async {
    const key = ValueKey('all');
    final rig = await FloatingRoundRig.pump(
      tester,
      around: (child) => RepaintBoundary(key: key, child: child),
      style: FloatingRoundStyle.android.copyWith(
        ring: const FloatingRoundRing(color: Color(0xFFFF0000)),
      ),
    );
    await rig.run(300);
    final middle = rig.rect.center;
    // The middle of the line, 58.5 out, at an hour of the clock.
    Future<bool> isRed(double hour) async {
      final image = await captureImage(tester.element(find.byKey(key)));
      final data = await image.toByteData();
      final at =
          middle + Offset.fromDirection((hour / 12 - .25) * 2 * math.pi, 58.5);
      final byte = (at.dy.floor() * image.width + at.dx.floor()) * 4;
      image.dispose();
      return data!.getUint8(byte) > 200 && data.getUint8(byte + 1) < 60;
    }

    Future<List<bool>> hours() async => (await tester.runAsync(
      () async => [
        for (final hour in const [1.0, 4.0, 8.0]) await isRed(hour),
      ],
    ))!;
    rig.player.voice.position = const Duration(seconds: 5);
    await tester.pump(const Duration(milliseconds: 16));
    expect(await hours(), [true, false, false]);
    rig.player.voice.position = const Duration(seconds: 15);
    await tester.pump(const Duration(milliseconds: 16));
    expect(await hours(), [true, true, true]);
    rig.player.voice.pause();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  group('a host', () {
    testWidgets('gives its own size, ring and disc by values', (tester) async {
      final rig = await FloatingRoundRig.pump(
        tester,
        policy: FloatingMediaPolicy.android.copyWith(
          size: const FloatingMediaSize(extent: 80),
        ),
      );
      await rig.run(300);
      expect(rig.rect.size, const Size.square(80));
    });

    testWidgets('draws any part, and the rest stays', (tester) async {
      Widget part(String name) =>
          ColoredBox(key: ValueKey(name), color: const Color(0xFF00FF00));
      final rig = await FloatingRoundRig.pump(
        tester,
        parts: FloatingRoundParts(
          disc: (_, _) => part('disc'),
          ring: (_, _) => part('ring'),
          standIn: (_, _) => part('standIn'),
        ),
      );
      await rig.run(300);
      expect(find.byKey(const ValueKey('disc')), findsOneWidget);
      expect(find.byKey(const ValueKey('ring')), findsOneWidget);
      expect(find.byType(FloatingRoundRingView), findsNothing);
      expect(find.byType(Texture), findsOneWidget);
      expect(find.byKey(const ValueKey('standIn')), findsNothing);
      rig.player.voice.picture.value = const PlayerState();
      await tester.pump();
      expect(find.byKey(const ValueKey('standIn')), findsOneWidget);
    });
  });
}
