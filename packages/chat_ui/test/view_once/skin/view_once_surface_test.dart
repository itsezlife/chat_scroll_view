/// The surface a view-once item plays on, over a chat page.
///
/// **Seam:** `ViewOnceSurface.open`, its slots and its style.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import 'view_once_skin_rig.dart';

void main() {
  final strings = ChromeStringsPresets.english.viewOnce!;
  Finder button(String words) => find.text(words);

  group('opens', () {
    for (final platform in [
      SoundPlatform.android,
      SoundPlatform.ios,
      SoundPlatform.desktop,
    ]) {
      testWidgets('V-43, P-65 ${platform.name}: the message, its words and a '
          'close button, in the chrome\'s text', (tester) async {
        final rig = await ViewOnceSkinRig.pump(tester, platform: platform);
        await rig.open();
        expect(rig.message, findsOneWidget);
        expect(find.text(strings.voiceHint), findsOneWidget);
        expect(button(strings.closeAndDelete), findsOneWidget);
        expectChromeText(tester);
      });
    }

    testWidgets('from its row towards the middle', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      final row = rig.rowRect;
      await rig.open(settle: Duration.zero);
      expect(rig.messageRect.top, closeTo(row.top, 1));
      expect(rig.messageRect.left, closeTo(row.left, 1));
      await rig.run(const Duration(seconds: 1));
      expect(rig.messageRect.center.dy, lessThan(row.center.dy - 30));
      expect(rig.messageRect.left, closeTo(row.left, 1));
    });

    testWidgets('Android: higher for a bar under the window', (tester) async {
      Future<double> middle() async {
        final rig = await ViewOnceSkinRig.pump(tester);
        await rig.open();
        final middle = rig.messageRect.center.dy;
        await tester.pumpWidget(const SizedBox());
        return middle;
      }

      final bare = await middle();
      tester.view.viewPadding = const FakeViewPadding(bottom: 48);
      expect(await middle(), moreOrLessEquals(bare - 24, epsilon: 0.01));
    });

    testWidgets('its row stands empty meanwhile', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      expect(rig.showsRow, isTrue);
      await rig.open();
      expect(rig.showsRow, isFalse);
    });

    testWidgets('a burst of taps opens one', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      for (var i = 0; i < 5; i++) {
        rig.openSurface().ignore();
      }
      await rig.run(const Duration(milliseconds: 700));
      expect(rig.message, findsOneWidget);
      expect(rig.once.backend.created, hasLength(1));
    });

    testWidgets('the keyboard goes and does not come back', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      rig.field.requestFocus();
      await tester.pump();
      expect(rig.field.hasPrimaryFocus, isTrue);
      await rig.open();
      expect(rig.field.hasFocus, isFalse);
      await tester.tap(button(strings.closeAndDelete));
      await rig.run(const Duration(seconds: 3));
      expect(rig.message, findsNothing);
      expect(rig.field.hasFocus, isFalse);
    });

    testWidgets('one that is refused tells why, and nothing opens', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      rig.once.device.volume = 0;
      await rig.open();
      expect(rig.refused, [ViewOnceRefusal.soundOff]);
      expect(rig.message, findsNothing);
      expect(rig.showsRow, isTrue);
    });

    testWidgets('P-68 web: it opens elsewhere', (tester) async {
      final rig = await ViewOnceSkinRig.pump(
        tester,
        platform: SoundPlatform.web,
      );
      await rig.open();
      expect(rig.refused, [ViewOnceRefusal.elsewhereOnly]);
      expect(rig.message, findsNothing);
    });

    testWidgets('an own message says who it waits for, the name bold', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(tester, isIncoming: false);
      await rig.open();
      final words = find.text(strings.sentVoiceHint('Ada'));
      expect(words, findsOneWidget);
      final runs = <String, FontWeight?>{};
      tester
          .widget<RichText>(
            find.descendant(of: words, matching: find.byType(RichText)),
          )
          .text
          .visitChildren((span) {
            if (span case TextSpan(:final text?)) {
              runs[text] = span.style?.fontWeight;
            }
            return true;
          });
      expect(runs['Ada'], FontWeight.w700);
      expect(button(strings.close), findsOneWidget);
    });

    testWidgets('a round video grows to the middle', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester, isRound: true, top: 400);
      await rig.open();
      expect(rig.messageRect.width, closeTo(331.2, 1));
      expect(rig.messageRect.center.dy, closeTo(400, 1));
      expect(find.text(strings.roundHint), findsOneWidget);
    });

    testWidgets('without motion it is there at once', (tester) async {
      final rig = await ViewOnceSkinRig.pump(
        tester,
        speed: ChromeMotionSpeed.instant,
      );
      final row = rig.rowRect;
      await rig.open(settle: const Duration(milliseconds: 17));
      expect(rig.messageRect.center.dy, lessThan(row.center.dy - 30));
    });

    testWidgets('it needs no still of the chat', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester, hasSource: false);
      await rig.open();
      expect(rig.message, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('words', () {
    testWidgets('Android: they go after a while', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      await rig.open();
      expect(find.text(strings.voiceHint).hitTestable(), findsOneWidget);
      await rig.run(const Duration(seconds: 4));
      expect(find.text(strings.voiceHint).hitTestable(), findsNothing);
    });

    testWidgets('a tap takes them away, and closes nothing', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester, isIncoming: false);
      await rig.open();
      await tester.tap(find.text(strings.sentVoiceHint('Ada')));
      await rig.run(const Duration(milliseconds: 500));
      expect(
        find.text(strings.sentVoiceHint('Ada')).hitTestable(),
        findsNothing,
      );
      expect(rig.message, findsOneWidget);
    });

    for (final (isRound, align) in [
      (false, TextAlign.start),
      (true, TextAlign.center),
    ]) {
      testWidgets('Android: ${isRound ? 'a round' : 'a voice'}\'s lines start '
          'at ${align.name}', (tester) async {
        final rig = await ViewOnceSkinRig.pump(tester, isRound: isRound);
        await rig.open();
        final words = isRound ? strings.roundHint : strings.voiceHint;
        expect(tester.widget<Text>(find.text(words)).textAlign, align);
      });
    }

    for (final (isRound, gap) in [(false, 11.0), (true, 14.4)]) {
      testWidgets('Android: the arrow ends $gap over '
          '${isRound ? 'a round' : 'a voice'}', (tester) async {
        final rig = await ViewOnceSkinRig.pump(tester, isRound: isRound);
        await rig.open();
        final words = tester.getRect(
          find.text(isRound ? strings.roundHint : strings.voiceHint),
        );
        const underWords = 8 + 6;
        expect(
          rig.messageRect.top - words.bottom - underWords,
          moreOrLessEquals(gap, epsilon: 0.01),
        );
      });
    }

    testWidgets('they stand over the message, on the screen', (tester) async {
      for (final direction in TextDirection.values) {
        final rig = await ViewOnceSkinRig.pump(tester, direction: direction);
        await rig.open();
        final box = tester.getRect(find.text(strings.voiceHint));
        expect(box.bottom, lessThan(rig.messageRect.top));
        expect(box.left, greaterThanOrEqualTo(8));
        expect(box.right, lessThanOrEqualTo(392));
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('closes', () {
    testWidgets('P-67 the button: a got message crumbles, and its bubble does '
        'not come back under it', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      await rig.open();
      await tester.tap(button(strings.closeAndDelete));
      await tester.pump();
      expect(rig.once.spent, [rig.request]);
      expect(rig.showsRow, isFalse);
      expect(find.byType(ViewOnceDustView), findsOneWidget);
      await rig.run(const Duration(milliseconds: 700));
      // The chat is back under the dust, and takes a touch.
      expect(rig.message, findsNothing);
      await tester.tapAt(const Offset(390, 300));
      expect(rig.behind, 1);
      await rig.run(const Duration(seconds: 2));
      expect(find.byType(ViewOnceDustView), findsNothing);
    });

    testWidgets('an own message goes back to where its row is now', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(tester, isIncoming: false);
      await rig.open();
      rig.moveRow(200);
      await tester.tap(button(strings.close));
      await rig.run(const Duration(milliseconds: 320));
      expect(rig.messageRect.top, closeTo(200, 6));
      expect(rig.showsRow, isFalse);
      await rig.run(const Duration(milliseconds: 100));
      expect(rig.message, findsNothing);
      expect(rig.showsRow, isTrue);
      expect(rig.once.spent, isEmpty);
      expect(find.byType(ViewOnceDustView), findsNothing);
    });

    testWidgets('the row hears of the way there and back, and of no other', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(tester, isIncoming: false);
      final away = rig.once.once.away;
      final row = rig.rowRect;
      await rig.open(settle: Duration.zero);
      expect(away.value, ViewOnceAway.home);
      await rig.run(const Duration(seconds: 1));
      expect(away.value.share, 1);
      expect(
        away.value.shift,
        offsetMoreOrLessEquals(rig.messageRect.topLeft - row.topLeft),
      );
      await tester.tap(button(strings.close));
      await rig.run(const Duration(milliseconds: 100));
      expect(away.value.share, inExclusiveRange(0, 1));
      expect(
        away.value.shift,
        offsetMoreOrLessEquals(rig.messageRect.topLeft - row.topLeft),
      );
      await rig.run(const Duration(seconds: 1));
      expect(away.value, ViewOnceAway.home);

      final got = await ViewOnceSkinRig.pump(tester);
      await got.open();
      await tester.tap(button(strings.closeAndDelete));
      await got.run(const Duration(milliseconds: 100));
      expect(got.once.once.away.value, ViewOnceAway.gone);
      await got.run(const Duration(seconds: 3));
    });

    testWidgets('one whose row has gone fades', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester, isIncoming: false);
      await rig.open();
      final there = rig.messageRect;
      rig.removeRow();
      rig.once.once.gone();
      await rig.run(const Duration(milliseconds: 100));
      expect(rig.messageRect, there);
      await rig.run(const Duration(seconds: 1));
      expect(rig.message, findsNothing);
    });

    testWidgets('at its end it closes by itself, and the player goes once it '
        'has left', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      await rig.open();
      final engine = rig.once.engine..advance(const Duration(seconds: 11));
      await tester.pump();
      expect(engine.isDisposed, isFalse);
      await rig.run(const Duration(seconds: 3));
      expect(engine.isDisposed, isTrue);
      expect(rig.once.once.value, const ViewOnceState.closed());
      expect(rig.message, findsNothing);
    });

    testWidgets('a burst on the button closes once', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      await rig.open();
      final at = tester.getCenter(button(strings.closeAndDelete));
      for (var i = 0; i < 6; i++) {
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await rig.run(const Duration(seconds: 3));
      expect(rig.once.spent, hasLength(1));
      expect(rig.navigator.currentState!.canPop(), isFalse);
    });

    testWidgets('Android: back asks; Continue plays on, Delete closes', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      await rig.open();
      await tester.binding.handlePopRoute();
      await rig.run(const Duration(milliseconds: 400));
      expect(find.text(strings.closeVoiceTitle), findsOneWidget);
      expectChromeText(tester);
      await tester.tap(find.text(strings.goOn));
      await rig.run(const Duration(milliseconds: 400));
      expect(find.text(strings.closeVoiceTitle), findsNothing);
      expect(rig.once.phase, ViewOncePhase.playing);
      await tester.binding.handlePopRoute();
      await rig.run(const Duration(milliseconds: 400));
      await tester.tap(find.text(strings.delete));
      await rig.run(const Duration(seconds: 3));
      expect(rig.message, findsNothing);
      expect(rig.once.spent, hasLength(1));
      expect(rig.navigator.currentState!.canPop(), isFalse);
    });

    testWidgets('a question goes with an item that ends', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      await rig.open();
      await tester.binding.handlePopRoute();
      await rig.run(const Duration(milliseconds: 400));
      rig.once.engine.advance(const Duration(seconds: 11));
      await rig.run(const Duration(seconds: 3));
      expect(find.text(strings.closeVoiceTitle), findsNothing);
      expect(rig.message, findsNothing);
      expect(rig.navigator.currentState!.canPop(), isFalse);
    });

    testWidgets('desktop: Escape closes, another key goes nowhere', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(
        tester,
        platform: SoundPlatform.desktop,
      );
      await rig.open();
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.space), isTrue);
      expect(rig.once.phase, ViewOncePhase.playing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await rig.run(const Duration(seconds: 1));
      expect(rig.message, findsNothing);
    });

    for (final (platform, isIncoming, closes) in [
      (SoundPlatform.android, true, false),
      (SoundPlatform.android, false, true),
      (SoundPlatform.ios, true, true),
      (SoundPlatform.desktop, true, false),
    ]) {
      testWidgets(
        '${platform.name}: a press beside ${isIncoming ? 'a got' : 'an '
                  'own'} message ${closes ? 'closes it' : 'does nothing'}',
        (tester) async {
          final rig = await ViewOnceSkinRig.pump(
            tester,
            platform: platform,
            isIncoming: isIncoming,
          );
          await rig.open();
          await tester.tapAt(const Offset(200, 120));
          await rig.run(const Duration(seconds: 3));
          expect(rig.message, closes ? findsNothing : findsOneWidget);
          expect(rig.behind, 0);
        },
      );
    }

    testWidgets('a press on the message does not close it, and goes on with a '
        'held one', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester, isIncoming: false);
      await rig.open();
      await tester.tapAt(rig.messageRect.center);
      await rig.run(const Duration(milliseconds: 500));
      expect(rig.message, findsOneWidget);
      expect(rig.once.phase, ViewOncePhase.playing);
    });

    testWidgets('one that cannot be read tells why once it has left', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      await rig.open();
      rig.once.engine.fail(StateError('broken'));
      await rig.run(const Duration(seconds: 3));
      expect(rig.refused, [ViewOnceRefusal.unplayable]);
      expect(rig.message, findsNothing);
    });

    testWidgets('a host that takes its pages away lets it go', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      await rig.open();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(rig.once.once.value, const ViewOnceState.closed());
    });
  });

  group('gives the device back', () {
    for (final (how, isIncoming, leave)
        in <(String, bool, Future<void> Function(ViewOnceSkinRig))>[
          (
            'at its end',
            true,
            (rig) async => rig.once.engine.advance(const Duration(seconds: 11)),
          ),
          (
            'by its button',
            true,
            (rig) => rig.tester.tap(button(strings.closeAndDelete)),
          ),
          (
            'by a back that is answered with Delete',
            true,
            (rig) async {
              await rig.tester.binding.handlePopRoute();
              await rig.run(const Duration(milliseconds: 400));
              await rig.tester.tap(find.text(strings.delete));
            },
          ),
          (
            'by a press beside it',
            false,
            (rig) => rig.tester.tapAt(const Offset(200, 120)),
          ),
          ('as its message goes', true, (rig) async => rig.once.once.gone()),
          (
            'as its route is taken from under it',
            true,
            (rig) async =>
                rig.navigator.currentState!.popUntil((route) => route.isFirst),
          ),
          (
            'as the app takes its pages away',
            true,
            (rig) => rig.tester.pumpWidget(const SizedBox()),
          ),
        ]) {
      testWidgets(how, (tester) async {
        final rig = await ViewOnceSkinRig.pump(tester, isIncoming: isIncoming);
        await rig.open();
        expect(rig.once.device.guarded?.isHidden, isTrue);
        await leave(rig);
        await rig.run(const Duration(seconds: 3));
        expect(rig.once.device.guarded, isNull);
        expect(rig.once.device.isHeard, isFalse);
      });
    }

    testWidgets('not while the app is out of sight: it plays on, hidden in '
        'the list of apps too', (tester) async {
      final rig = await ViewOnceSkinRig.pump(tester);
      await rig.open();
      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      expect(rig.once.phase, ViewOncePhase.playing);
      expect(rig.once.device.guarded?.isHidden, isTrue);
      [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pump();
      await tester.tap(button(strings.closeAndDelete));
      await rig.run(const Duration(seconds: 3));
      expect(rig.once.device.guarded, isNull);
    });
  });

  group('swaps', () {
    testWidgets('every part is the host\'s to draw', (tester) async {
      Widget slot(String name) =>
          Text(name, key: ValueKey('slot-$name'), textDirection: .ltr);
      final voice = await ViewOnceSkinRig.pump(
        tester,
        slots: ViewOnceSlots(
          backdrop: (_, _, _) => slot('backdrop'),
          waveform: (_, _, _) => slot('waveform'),
          control: (_, _, _) => slot('control'),
          hint: (_, _, _) => slot('hint'),
          close: (_, _, _) => slot('close'),
        ),
      );
      await voice.open();
      for (final name in ['backdrop', 'waveform', 'control', 'hint', 'close']) {
        expect(find.byKey(ValueKey('slot-$name')), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      final ring = await ViewOnceSkinRig.pump(
        tester,
        isRound: true,
        slots: ViewOnceSlots(ring: (_, _, _) => slot('ring')),
      );
      await ring.open();
      expect(find.byKey(const ValueKey('slot-ring')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      final round = await ViewOnceSkinRig.pump(
        tester,
        isRound: true,
        slots: ViewOnceSlots(round: (_, _, _) => slot('round')),
      );
      await round.open();
      expect(find.byKey(const ValueKey('slot-round')), findsOneWidget);
    });

    testWidgets('another style moves the button, the message and the words', (
      tester,
    ) async {
      final rig = await ViewOnceSkinRig.pump(
        tester,
        style: ViewOnceStyle.android.copyWith(
          place: const ViewOnceSpot(pull: 0, isCentred: true),
          button: const ViewOnceButtonLook(bottom: 100, height: 50),
          hint: const ViewOnceHintLook(gap: 40, isCentred: true),
        ),
      );
      await rig.open();
      expect(rig.messageRect.center.dx, closeTo(200, 1));
      expect(rig.messageRect.center.dy, closeTo(400, 1));
      final close = tester.getRect(find.byKey(ViewOnceSurface.closeKey));
      expect(close.bottom, closeTo(700, 0.1));
      expect(close.height, 50);
      expect(
        tester.getRect(find.text(strings.voiceHint)).center.dx,
        closeTo(200, 1),
      );
    });

    testWidgets('without dust a spent one fades', (tester) async {
      final rig = await ViewOnceSkinRig.pump(
        tester,
        style: const ViewOnceStyle(dust: null),
      );
      await rig.open();
      await tester.tap(button(strings.closeAndDelete));
      await rig.run(const Duration(milliseconds: 100));
      expect(find.byType(ViewOnceDustView), findsNothing);
      await rig.run(const Duration(seconds: 1));
      expect(rig.message, findsNothing);
    });
  });
}
