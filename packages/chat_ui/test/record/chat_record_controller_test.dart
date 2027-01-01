/// The record control of one chat, on a session with no recorder.
library;

import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart' show SendActionKind;
import 'package:fake_async/fake_async.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'chat_record_rig.dart';

void main() {
  // Inside a widget test, for the gesture binding a velocity is read by.
  void check(String name, void Function(FakeAsync async) body) =>
      testWidgets(name, (tester) async => fakeAsync(body));

  const take = RecordedTake(
    path: '/kept',
    kind: RecordKind.voice,
    duration: Duration(seconds: 7),
    waveform: [1, 2],
  );

  group('the press', () {
    check('held it records and says how far it slid, let go it sends', (async) {
      final rig = ChatRecordRig(async)..down();
      expect(rig.record.value.isPressed, isTrue);
      expect(rig.phase, isA<RecordPhase$Idle>());
      rig.wait(150);
      expect(rig.phase, isA<RecordPhase$RecordingHeld>());
      expect(rig.record.value.panel, ChatRecordPanel.recording);
      expect(rig.record.value.isRecording, isTrue);
      rig
        ..session.record(const Duration(seconds: 1))
        ..slide(-1, 0)
        ..slide(-36, 0);
      expect(rig.record.value.progress.cancel, closeTo(0.25, 1e-9));
      rig.up();
      expect(rig.takes.single.$1, 'chat');
      expect(rig.takes.single.$2.duration, const Duration(seconds: 1));
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.record.value.panel, ChatRecordPanel.none);
      expect(rig.record.value.isPressed, isFalse);
    });

    check('slid aside it cancels, slid up it locks', (async) {
      final rig = ChatRecordRig(async)
        ..hold()
        ..slide(0, 0)
        ..slide(-140, 0);
      expect(rig.phase, isA<RecordPhase$Idle>());
      rig
        ..up()
        ..hold()
        ..slide(0, 0)
        ..slide(0, -57);
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
      rig.up();
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
      expect(rig.takes, isEmpty);
    });

    check('TB-04 let go too early it says so until the next one', (async) {
      final rig = ChatRecordRig(async);
      rig.session.holdsStart = true;
      rig
        ..down()
        ..wait(200);
      expect(rig.phase, isA<RecordPhase$Starting>());
      expect(rig.record.value.wasTooShort, isFalse);
      rig.up();
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.record.value.wasTooShort, isTrue);
      rig
        ..down()
        ..wait(200);
      expect(rig.record.value.wasTooShort, isFalse);
      rig.record.tap(RecordButton.cancel);
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.record.value.wasTooShort, isFalse);
    });

    check('TB-03 locked before it records, it says so at once', (async) {
      final rig = ChatRecordRig(async);
      rig.session.holdsStart = true;
      rig
        ..down()
        ..wait(200);
      expect(rig.record.value.isLocked, isFalse);
      rig
        ..slide(0, 0)
        ..slide(0, -57);
      expect(rig.phase, isA<RecordPhase$Starting>());
      expect(rig.record.value.isLocked, isTrue);
      rig
        ..up()
        ..record.tap(RecordButton.cancel);
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.record.value.isLocked, isFalse);
      rig
        ..down()
        ..wait(200);
      expect(rig.phase, isA<RecordPhase$Starting>());
      expect(rig.record.value.isLocked, isFalse);
    });

    check('TB-10 TB-11 TB-12 TB-13 a start may be drawn once nothing asks any '
        'more', (async) {
      for (final platform in SoundPlatform.values) {
        final policy = ChatRecordPolicy.of(platform);
        for (final (policy, checking, asking) in [
          (policy, false, false),
          (policy.copyWith(showsBeforeAccess: true), true, true),
        ]) {
          final rig = ChatRecordRig(async, policy: policy);
          final rules = Completer<bool>();
          rig.session
            ..rules = RecordRules(mayStart: (ownerKey, kind) => rules.future)
            ..asksNext = true
            ..holdsStart = true;
          RecordStartStep step() => (rig.phase as RecordPhase$Starting).step;
          bool shows() => rig.record.value.showsStart;

          expect(shows(), isFalse);
          rig.record.activate();
          async.flushMicrotasks();
          expect(step(), RecordStartStep.checking);
          expect(shows(), checking, reason: platform.name);
          rules.complete(true);
          async.flushMicrotasks();
          expect(step(), RecordStartStep.asking);
          expect(shows(), asking, reason: platform.name);
          rig.session.answer(allowed: true);
          async.flushMicrotasks();
          expect(step(), RecordStartStep.opening);
          expect(shows(), isTrue, reason: platform.name);
          rig.session.open();
          async.flushMicrotasks();
          expect(rig.record.value.isRecording, isTrue);
          expect(shows(), isFalse);
        }
      }
    });

    check('TB-15 let go under the question it tells no hint, before it does', (
      async,
    ) {
      List<RecordHint> hintsAt(RecordStartStep step) {
        final rules = Completer<bool>();
        final rig = ChatRecordRig(async)
          ..session.rules = RecordRules(
            mayStart: (ownerKey, kind) => rules.future,
          )
          ..session.asksNext = true
          ..down()
          ..wait(200);
        if (step == RecordStartStep.asking) {
          rules.complete(true);
          async.flushMicrotasks();
        }
        expect((rig.phase as RecordPhase$Starting).step, step);
        rig.up();
        expect(rig.phase, isA<RecordPhase$Idle>());
        return [
          for (final intent in rig.requests)
            if (intent is RecordIntent$ShowHint) intent.hint,
        ];
      }

      expect(hintsAt(RecordStartStep.checking), [RecordHint.hold]);
      expect(hintsAt(RecordStartStep.asking), isEmpty);
    });

    check('TB-16 the camera is told from the start on, a voice has none', (
      async,
    ) {
      final rig = ChatRecordRig(async)..record.switchKind(RecordKind.round);
      rig.session.holdsStart = true;
      expect(rig.record.value.camera, isNull);
      rig.record.activate();
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$Starting>());
      expect(rig.record.value.camera, rig.session.camera);
      rig.session.open();
      async.flushMicrotasks();
      expect(rig.record.value.isRecording, isTrue);
      expect(rig.record.value.camera, rig.session.camera);
      rig.record.setFlash(on: true);
      expect(rig.record.value.camera!.isFlashOn, isTrue);
      rig.session.pause();
      expect(rig.phase, isA<RecordPhase$Paused>());
      expect(rig.record.value.camera, isNotNull);
      rig.record.tap(RecordButton.cancel);
      async.flushMicrotasks();
      expect(rig.record.value.camera, isNull);

      final voice = ChatRecordRig(async);
      voice.session.holdsStart = true;
      voice.record.activate();
      async.flushMicrotasks();
      expect(voice.phase, isA<RecordPhase$Starting>());
      expect(voice.record.value.camera, isNull);
    });

    check('TB-05 TB-06 let go before the shortest it tells to hold, while '
        'hardly anything is recorded', (async) {
      List<RecordHint> hintsAfter(
        int recorded, {
        ChatRecordPolicy policy = ChatRecordPolicy.android,
      }) {
        final rig =
            ChatRecordRig(
                async,
                policy: policy,
                minimum: const Duration(milliseconds: 800),
              )
              ..down()
              ..wait(400)
              ..session.record(Duration(milliseconds: recorded))
              ..up();
        expect(rig.phase, isA<RecordPhase$Idle>());
        expect(rig.takes, isEmpty);
        return [
          for (final intent in rig.requests)
            if (intent is RecordIntent$ShowHint) intent.hint,
        ];
      }

      expect(hintsAfter(0), [RecordHint.hold]);
      expect(hintsAfter(99), [RecordHint.hold]);
      expect(hintsAfter(100), isEmpty);
      expect(hintsAfter(799), isEmpty);
      final own = ChatRecordPolicy.android.copyWith(
        hintsUnder: const Duration(milliseconds: 400),
      );
      expect(hintsAfter(399, policy: own), [RecordHint.hold]);
      expect(hintsAfter(400, policy: own), isEmpty);
      expect(hintsAfter(0, policy: ChatRecordPolicy.desktop), isEmpty);
    });

    check('a cancelled one tells nothing', (async) {
      final rig = ChatRecordRig(async)
        ..down()
        ..wait(200)
        ..record.tap(RecordButton.cancel);
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.requests, isEmpty);
    });

    check('with one kind a tap tells to hold once', (async) {
      final rig = ChatRecordRig(async, kinds: {RecordKind.round})
        ..session.holdsStart = true
        ..tapButton();
      expect(rig.requests, [const RecordIntent.showHint(RecordHint.hold)]);
    });

    check('mirrored, it cancels to the right', (async) {
      final rig = ChatRecordRig(async)
        ..record.isMirrored = true
        ..hold()
        ..slide(0, 0)
        ..slide(-140, 0);
      expect(rig.phase, isA<RecordPhase$RecordingHeld>());
      rig.slide(140, 0);
      expect(rig.phase, isA<RecordPhase$Idle>());
    });

    check('the row the skin gives shortens the way to cancel', (async) {
      final rig = ChatRecordRig(async)
        ..record.layout = const ChatRecordLayout(rowWidth: 200)
        ..hold()
        ..slide(0, 0)
        ..slide(-70, 0);
      expect(rig.phase, isA<RecordPhase$Idle>());
    });

    check('a flick to the side of an iOS press cancels', (async) {
      final rig = ChatRecordRig(async, policy: ChatRecordPolicy.ios)..hold();
      for (var step = 1; step <= 5; step++) {
        rig
          ..wait(10)
          ..slide(-10.0 * step, 0);
      }
      rig.up();
      expect(rig.takes, isEmpty);
      expect(rig.moments.last, 'cancelled');
    });

    check('by place, letting go over no part of the control cancels', (async) {
      bool button(Offset at) => at.dx > 250;
      bool bar(Offset at) => at.dx < 100;
      final rig = ChatRecordRig(async, policy: ChatRecordPolicy.desktop)
        ..record.addRegion(button)
        ..record.addRegion(bar)
        ..hold(kind: PointerDeviceKind.mouse)
        ..slide(-250, 0)
        ..up();
      expect(rig.takes, hasLength(1), reason: 'over the bar');
      rig
        ..hold(kind: PointerDeviceKind.mouse)
        ..slide(-150, 0)
        ..up();
      expect(rig.takes, hasLength(1), reason: 'between them');
    });

    check('the system takes it: locked, not lost', (async) {
      final rig = ChatRecordRig(async)..hold();
      rig.record.onPointer(const PointerCancelEvent(pointer: 1));
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
    });

    check('a second finger is left out', (async) {
      final rig = ChatRecordRig(async)..hold();
      rig.record
        ..onPointer(const PointerDownEvent(pointer: 9))
        ..onPointer(const PointerUpEvent(pointer: 9));
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$RecordingHeld>());
    });

    check('a tap switches the kind and asks the skin for the hint', (async) {
      final rig = ChatRecordRig(async)..tapButton();
      expect(rig.record.value.kind, RecordKind.round);
      expect(rig.store.kinds, {'chat': RecordKind.round});
      expect(rig.requests, [const RecordIntent.showHint(RecordHint.hold)]);
      expect(rig.moments, ['kindSwitched']);
    });

    check('a burst of taps on send sends once and does no more', (async) {
      final rig = ChatRecordRig(async)..lock();
      for (var tap = 0; tap < 5; tap++) {
        rig
          ..tapButton()
          ..wait(40);
      }
      expect(rig.takes, hasLength(1));
      expect(rig.record.value.kind, RecordKind.voice);
      expect(rig.phase, isA<RecordPhase$Idle>());
      rig
        ..wait(500)
        ..hold();
      expect(rig.phase, isA<RecordPhase$RecordingHeld>());
    });
  });

  group('V-18 entry', () {
    check('R-22 a denied kind starts no session and is reported', (async) {
      final rig = ChatRecordRig(
        async,
        capabilities: denying(voice: true, round: true),
      );
      expect(rig.record.value.isForbidden, isTrue);
      expect(rig.record.value.denial, const DenialReason.everyone());
      rig.down();
      expect(rig.feedback.denials, [
        (
          action: CapabilityAction.sendVoice,
          reason: const DenialReason.everyone(),
        ),
      ]);
      rig
        ..wait(300)
        ..up();
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.requests, isEmpty);
      expect(rig.moments, ['recordRefused']);
    });

    check('R-22 the other kind is a tap away, and holding is denied', (async) {
      final rig = ChatRecordRig(async, capabilities: denying(voice: true));
      expect(rig.record.value.isForbidden, isFalse);
      rig
        ..hold()
        ..up();
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.feedback.denials.single.action, CapabilityAction.sendVoice);
      rig.tapButton();
      expect(rig.record.value.kind, RecordKind.round);
      rig.hold();
      expect(rig.phase, isA<RecordPhase$RecordingHeld>());
    });

    check('R-22 a tap does not switch to a denied kind', (async) {
      final rig = ChatRecordRig(async, capabilities: denying(round: true))
        ..tapButton();
      expect(rig.record.value.kind, RecordKind.voice);
      expect(rig.requests, [const RecordIntent.showHint(RecordHint.hold)]);
    });

    check('R-20 a kind that is not offered is never recorded', (async) {
      final rig = ChatRecordRig(async, kinds: const {RecordKind.voice});
      rig.session.switchKind('another', RecordKind.round);
      expect(rig.record.value.kind, RecordKind.voice);
      rig.hold();
      expect(rig.phase.kind, RecordKind.voice);
      expect(rig.moments, ['started'], reason: 'nobody switched the kind');
    });

    check('attempts in a row reach the host once a while', (async) {
      final rig = ChatRecordRig(
        async,
        capabilities: denying(voice: true, round: true),
      );
      for (var tap = 0; tap < 5; tap++) {
        rig
          ..tapButton()
          ..wait(100);
      }
      expect(rig.feedback.denials, hasLength(1));
      expect(rig.moments, hasLength(5));
      rig
        ..async.elapse(rig.policy.deniedRepeatWindow)
        ..tapButton();
      expect(rig.feedback.denials, hasLength(2));
    });

    check('rights that change are shown at once', (async) {
      final rig = ChatRecordRig(async);
      rig.capabilities.set(denying(voice: true, round: true));
      expect(rig.record.value.isForbidden, isTrue);
      rig.capabilities.set(const ChatCapabilities());
      expect(rig.record.value.denial, isNull);
    });

    for (final (name, policy) in [
      ('desktop', ChatRecordPolicy.desktop),
      ('web', ChatRecordPolicy.web),
    ]) {
      check('R-23 $name: slow mode holds the start', (async) {
        final rig = ChatRecordRig(
          async,
          policy: policy,
          capabilities: slowFor(30),
        )..record.activate();
        async.flushMicrotasks();
        expect(rig.phase, isA<RecordPhase$Idle>());
        final denial = rig.feedback.denials.single;
        expect(denial.action, CapabilityAction.sendNow);
        expect(
          denial.reason,
          DenialReason.restricted(until: DateTime(2026, 1, 1, 0, 0, 30)),
        );
        async.elapse(const Duration(seconds: 30));
        rig.lock();
        expect(rig.phase, isA<RecordPhase$RecordingLocked>());
      });
    }

    for (final (name, policy) in [
      ('Android', ChatRecordPolicy.android),
      ('iOS', ChatRecordPolicy.ios),
    ]) {
      check('R-23 $name: slow mode holds the send, in the preview', (async) {
        final rig = ChatRecordRig(
          async,
          policy: policy,
          capabilities: slowFor(30),
        )..hold();
        expect(rig.phase, isA<RecordPhase$RecordingHeld>());
        rig.up();
        expect(rig.phase, isA<RecordPhase$Preview>());
        rig.record.activate();
        async.flushMicrotasks();
        expect(rig.phase, isA<RecordPhase$Preview>());
        expect(rig.takes, isEmpty);
        expect(rig.feedback.denials.first.action, CapabilityAction.sendNow);
        async.elapse(const Duration(seconds: 30));
        rig.record.activate();
        async.flushMicrotasks();
        expect(rig.takes, hasLength(1));
      });
    }

    check('R-26 a refusal is told, and never shown', (async) {
      final rig = ChatRecordRig(async);
      final panels = <ChatRecordPanel>{};
      rig.record.addListener(() => panels.add(rig.record.value.panel));
      rig
        ..session.refuseNext = const RecordRefusal.permission()
        ..down()
        ..wait(200);
      expect(rig.refusals, [const RecordRefusal.permission()]);
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(panels, {ChatRecordPanel.none});
      expect(rig.moments, ['refused']);
      rig.up();
      expect(rig.takes, isEmpty);
    });
  });

  group('without a pointer', () {
    check('activated it records by itself, activated again it sends', (async) {
      final rig = ChatRecordRig(async)..lock();
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
      rig.record.activate();
      async.flushMicrotasks();
      expect(rig.takes, hasLength(1));
      rig.record.activate();
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$Idle>(), reason: 'guarded');
    });

    check('raised, it records a voice whatever the button shows', (async) {
      final rig = ChatRecordRig(async);
      rig.record.switchKind(RecordKind.round);
      async.flushMicrotasks();
      expect(rig.record.start(raised: true), isTrue);
      async.flushMicrotasks();
      expect(rig.phase.kind, RecordKind.voice);
      expect(rig.record.isRaised, isTrue);
    });

    check('raised where no voice is offered, nothing records', (async) {
      final rig = ChatRecordRig(async, kinds: const {RecordKind.round});
      expect(rig.record.mayRecordVoice, isFalse);
      expect(rig.record.start(raised: true), isFalse);
      expect(rig.phase, isA<RecordPhase$Idle>());
    });

    check('the ear left, a raised one waits in its preview', (async) {
      final rig = ChatRecordRig(async);
      rig.record.start(raised: true);
      async.flushMicrotasks();
      rig.session.record(const Duration(seconds: 2));
      rig.record.lowered();
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$Preview>());
      expect(rig.record.isRaised, isTrue);

      expect(rig.record.resumeRaised(), isTrue);
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
      rig.record.lowered();
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$Preview>());
    });

    check('the ear left before a raised one records, it is off', (async) {
      final rig = ChatRecordRig(async);
      rig.record.start(raised: true);
      expect(rig.phase, isA<RecordPhase$Starting>());
      rig.record.lowered();
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.record.isRaised, isFalse);
    });

    check('the ear has no say in one begun by hand', (async) {
      final rig = ChatRecordRig(async)..lock();
      rig.record.lowered();
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
      expect(rig.record.isRaised, isFalse);
      rig.record.tap(RecordButton.pause);
      async.flushMicrotasks();
      expect(rig.record.resumeRaised(), isFalse);
      expect(rig.phase, isA<RecordPhase$Preview>());
    });

    check('a raised take that is gone leaves nothing to the next', (async) {
      final rig = ChatRecordRig(async);
      rig.record.start(raised: true);
      async.flushMicrotasks();
      rig.session.record(const Duration(seconds: 2));
      rig.record.lowered();
      async.flushMicrotasks();
      rig.record.tap(RecordButton.cancel);
      async.flushMicrotasks();
      rig.lock();
      expect(rig.record.isRaised, isFalse);
    });

    check('raised, it is one start', (async) {
      final rig = ChatRecordRig(async);
      expect(rig.record.start(raised: true), isTrue);
      async.flushMicrotasks();
      expect(rig.moments, ['raised']);
    });

    check('R-37 keys record, play, ask and send', (async) {
      final rig = ChatRecordRig(async, policy: ChatRecordPolicy.desktop);
      expect(rig.record.key(RecordKey.submit), isFalse);
      expect(rig.record.key(RecordKey.recordRound), isTrue);
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
      expect(rig.phase.kind, RecordKind.round);

      rig
        ..answer = false
        ..record.key(RecordKey.dismiss);
      async.flushMicrotasks();
      expect(rig.questions, [ChatRecordQuestion.discard]);
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());

      rig.record.tap(RecordButton.pause);
      expect(rig.record.value.panel, ChatRecordPanel.preview);
      expect(rig.record.key(RecordKey.togglePreview), isTrue);
      expect(rig.playback?.isPlaying, isTrue);
      expect(rig.record.key(RecordKey.togglePreview), isTrue);
      expect(rig.playback?.isPlaying, isFalse);
      expect(rig.requests, isEmpty, reason: 'the session plays it');
      expect(rig.record.key(RecordKey.submit), isTrue);
      async.flushMicrotasks();
      expect(rig.takes, hasLength(1));
    });

    check('a key for a denied kind says so', (async) {
      final rig = ChatRecordRig(
        async,
        policy: ChatRecordPolicy.desktop,
        capabilities: denying(round: true),
      );
      expect(rig.record.key(RecordKey.recordRound), isTrue);
      expect(
        rig.feedback.denials.single.action,
        CapabilityAction.sendRoundVideo,
      );
      expect(rig.phase, isA<RecordPhase$Idle>());
    });

    check('the preview is cut, opened once, recorded on, thrown away', (async) {
      final rig = ChatRecordRig(async)..lock();
      rig.session.record(const Duration(seconds: 3));
      rig.record.tap(RecordButton.pause);
      const range = RecordTrim(Duration.zero, Duration(milliseconds: 1500));
      rig.record.trim(range);
      expect((rig.phase as RecordPhase$Preview).take.trim, range);
      rig.record
        ..trim(null)
        ..tap(RecordButton.pause);
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
      rig.record.tap(RecordButton.cancel);
      expect(rig.phase, isA<RecordPhase$Idle>());
    });
  });

  group('R15 moments', () {
    check('each cue of the session is one moment', (async) {
      final rig = ChatRecordRig(async)
        ..hold()
        ..slide(0, 0)
        ..slide(0, -57)
        ..up();
      rig.record.tap(RecordButton.pause);
      rig.record.tap(RecordButton.pause);
      rig.session
        ..pause()
        ..resume();
      rig.record.activate();
      async.flushMicrotasks();
      expect(rig.moments, [
        'started',
        'locked',
        'stopped',
        'resumed',
        'paused',
        'resumed',
        'sent',
      ]);
    });

    check('another chat of the app plays none of them', (async) {
      final rig = ChatRecordRig(async);
      rig.open('other');
      rig
        ..lock()
        ..record.activate();
      async.flushMicrotasks();
      expect(rig.moments, ['started', 'sent']);
      rig.sink.played.clear();
      rig
        ..wait(1000)
        ..tapButton();
      expect(rig.moments, ['kindSwitched']);
    });

    check('sliding to where letting go cancels is one, each time', (async) {
      final rig = ChatRecordRig(async)..hold();
      rig.sink.played.clear();
      rig
        ..slide(0, 0)
        ..slide(-80, 0)
        ..slide(-90, 0)
        ..slide(-20, 0)
        ..slide(-85, 0);
      expect(rig.moments, ['recordCancelArmed', 'recordCancelArmed']);
    });
  });

  group('R-28 presence', () {
    check('the chat hears the kind while it records, then the end', (async) {
      final rig = ChatRecordRig(async)..hold();
      expect(rig.activity, isNotEmpty);
      expect(rig.activity.toSet(), {SendActionKind.recordingVoice});
      rig.up();
      expect(rig.activity.last, isNull);
      expect(rig.activity.where((kind) => kind == null), hasLength(1));
    });

    check('a pause is an end', (async) {
      final rig = ChatRecordRig(async)..preview();
      expect(rig.activity.last, isNull);
    });

    check('on the web nobody hears', (async) {
      final rig = ChatRecordRig(async, policy: ChatRecordPolicy.web)..lock();
      expect(rig.activity, isEmpty);
    });
  });

  group('coming and going', () {
    check('a locked take is kept under the chat and comes back', (async) {
      final rig = ChatRecordRig(async)..lock();
      expect(rig.record.leave(), RecordLeave.mayLeave);
      async.flushMicrotasks();
      expect(rig.store.takes.keys, ['chat']);
      expect(rig.phase, isA<RecordPhase$Idle>());
      rig.record.dispose();

      final again = rig.open('chat');
      expect(again.value.panel, ChatRecordPanel.preview);
      expect(
        (again.value.phase as RecordPhase$Preview).take.duration,
        const Duration(seconds: 1),
      );
    });

    check('disposing leaves without asking', (async) {
      final rig = ChatRecordRig(async, onLeave: RecordLeave.asksToPause)
        ..lock()
        ..record.dispose();
      async.flushMicrotasks();
      expect(rig.questions, isEmpty);
      expect(rig.store.takes.keys, ['chat']);
    });

    check('a take comes back once the session is free', (async) {
      final rig = ChatRecordRig(async);
      rig.store.takes['other'] = take;
      rig.lock();
      final other = rig.open('other');
      expect(other.value.isElsewhere, isTrue);
      expect(other.value.phase, isA<RecordPhase$Idle>());
      rig.record.leave();
      async.flushMicrotasks();
      expect((other.value.phase as RecordPhase$Preview).take, take);
    });

    check('a press in another chat never touches the recording', (async) {
      final rig = ChatRecordRig(async)..lock();
      final other = rig.open('other');
      rig.down(on: other);
      rig.wait(300);
      other
        ..activate()
        ..tap(RecordButton.cancel)
        ..setViewOnce(viewOnce: true)
        ..switchKind(RecordKind.round);
      expect(other.key(RecordKey.submit), isFalse);
      expect(other.leave(), RecordLeave.mayLeave);
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
      expect(rig.phase.ownerKey, 'chat');
    });

    check('letting go asks, and no is a veto', (async) {
      final rig = ChatRecordRig(async, onLeave: RecordLeave.asksToDiscard)
        ..answer = false
        ..lock();
      bool? gone;
      unawaited(rig.record.letGo().then((value) => gone = value));
      async.flushMicrotasks();
      expect(gone, isFalse);
      expect(rig.questions, [ChatRecordQuestion.discard]);
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());

      rig.answer = true;
      unawaited(rig.record.letGo().then((value) => gone = value));
      async.flushMicrotasks();
      expect(gone, isTrue);
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.store.takes, isEmpty);
    });

    check('letting go with a pause keeps the take', (async) {
      final rig = ChatRecordRig(async, onLeave: RecordLeave.asksToPause)
        ..lock();
      bool? gone;
      unawaited(rig.record.letGo().then((value) => gone = value));
      async.flushMicrotasks();
      expect(gone, isTrue);
      expect(rig.questions, [ChatRecordQuestion.pause]);
      expect(rig.store.takes.keys, ['chat']);
    });

    check('one question at a time', (async) {
      final rig = ChatRecordRig(async, onLeave: RecordLeave.asksToDiscard)
        ..answer = null
        ..lock();
      final answers = <bool>[];
      unawaited(rig.record.letGo().then(answers.add));
      unawaited(rig.record.letGo().then(answers.add));
      async.flushMicrotasks();
      expect(rig.questions, hasLength(1));
      expect(answers, [false]);
    });

    check('a send that fails after the chat left keeps the take', (async) {
      final rig = ChatRecordRig(async)
        ..gate = Completer<void>()
        ..takesEverything = false
        ..lock()
        ..record.activate();
      expect(rig.phase, isA<RecordPhase$Finishing>());
      expect(rig.record.value.panel, ChatRecordPanel.recording);
      rig.record.dispose();
      rig.gate!.complete();
      async.flushMicrotasks();
      expect(rig.session.phase.value, isA<RecordPhase$Idle>());
      expect(rig.store.takes.keys, ['chat']);
    });
  });

  check('R-42 it stops and waits for a decision', (async) {
    var decision = Completer<bool>();
    final rig = ChatRecordRig(
      async,
      maySend: (kind) => RecordSendAnswer.wait(decision.future),
    )..lock();
    rig.record.activate();
    async.flushMicrotasks();
    expect(rig.record.value.isRecording, isFalse);
    expect(rig.takes, isEmpty);
    decision.complete(false);
    async.flushMicrotasks();
    expect(rig.record.value.panel, ChatRecordPanel.preview);

    decision = Completer<bool>()..complete(true);
    rig.record.activate();
    async.flushMicrotasks();
    expect(rig.takes, hasLength(1));
  });

  group('a dictation the host started', () {
    ChatRecordRig dictate(FakeAsync async, {required FakeRecordTextSink sink}) {
      final rig = ChatRecordRig(
        async,
        speech: RecordSpeech(
          recogniser: FakeRecordRecogniser(),
          sink: sink,
          accessFor: (_) => RecordSpeechAccess.insteadOfVoice,
        ),
      );
      expect(rig.session.dictate('chat'), isTrue);
      async.flushMicrotasks();
      rig.session.hear(
        const SpokenText([
          SpokenWord('Hello', start: Duration.zero, end: Duration(seconds: 1)),
        ]),
      );
      return rig;
    }

    check('has the panel of a recording and is none', (async) {
      final rig = dictate(async, sink: FakeRecordTextSink());
      expect(rig.phase, isA<RecordPhase$DictatingHeld>());
      expect(rig.record.value.panel, ChatRecordPanel.recording);
      expect(rig.record.value.isRecording, isFalse);
      expect(rig.activity, isEmpty);
    });

    check('held, the button does nothing to it; locked, it sends the text', (
      async,
    ) {
      final sink = FakeRecordTextSink();
      final rig = dictate(async, sink: sink);
      rig.record.activate();
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$DictatingHeld>());
      rig.session.lock();
      rig.record.activate();
      async.flushMicrotasks();
      expect(sink.sent, hasLength(1));
      expect(rig.phase, isA<RecordPhase$Idle>());
    });
  });

  group('a dictation by the button', () {
    ({ChatRecordRig rig, FakeRecordTextSink sink}) open(
      FakeAsync async, {
      required RecordSpeechAccess access,
      ChatCapabilities? capabilities,
      RecordSpeechPolicy policy = RecordSpeechPolicy.android,
    }) {
      final sink = FakeRecordTextSink();
      final rig = ChatRecordRig(
        async,
        kinds: const {RecordKind.voice},
        capabilities: capabilities ?? const ChatCapabilities(),
        speech: RecordSpeech(
          recogniser: FakeRecordRecogniser(),
          sink: sink,
          accessFor: (_) => access,
          wantsTranscript: () => false,
        ),
        speechPolicy: policy,
      );
      return (rig: rig, sink: sink);
    }

    void hear(ChatRecordRig rig) => rig.session.hear(
      const SpokenText([
        SpokenWord('Hello', start: Duration.zero, end: Duration(seconds: 1)),
      ]),
    );

    check('where a voice is forbidden and a text is not: held it listens, let '
        'go the text goes to the field, and nothing is denied', (async) {
      final (:rig, :sink) = open(
        async,
        access: RecordSpeechAccess.insteadOfVoice,
        capabilities: denying(voice: true),
      );
      expect(rig.record.value.denial, isNull);
      expect(rig.record.value.isForbidden, isFalse);
      expect(rig.record.value.dictation, RecordDictationOffer.hold);
      rig
        ..down()
        ..wait(200);
      expect(rig.phase, isA<RecordPhase$DictatingHeld>());
      hear(rig);
      rig.up();
      expect(sink.kept, hasLength(1));
      expect(sink.sent, isEmpty);
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.feedback.denials, isEmpty);
      expect(rig.takes, isEmpty);
    });

    check('slid up it goes on by itself, paused and resumed, and the button '
        'sends the text', (async) {
      final (:rig, :sink) = open(
        async,
        access: RecordSpeechAccess.insteadOfVoice,
        capabilities: denying(voice: true),
      );
      rig
        ..down()
        ..wait(200)
        ..slide(0, 0)
        ..slide(0, -57)
        ..up();
      expect(rig.phase, isA<RecordPhase$DictatingLocked>());
      hear(rig);
      rig.record.tap(RecordButton.pause);
      expect(rig.phase, isA<RecordPhase$DictationPaused>());
      rig.record.tap(RecordButton.pause);
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$DictatingLocked>());
      rig
        ..down()
        ..up();
      expect(sink.sent, hasLength(1));
    });

    check('assistive technology starts one that goes on by itself', (async) {
      final (:rig, sink: _) = open(
        async,
        access: RecordSpeechAccess.insteadOfVoice,
        capabilities: denying(voice: true),
      );
      rig.record.activate();
      async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$DictatingLocked>());
    });

    check('beside a voice the slide up and aside turns it into one', (async) {
      final (:rig, sink: _) = open(
        async,
        access: RecordSpeechAccess.besideVoice,
        policy: RecordSpeechPolicy.android.copyWith(slides: true),
      );
      expect(rig.record.value.dictation, RecordDictationOffer.slide);
      rig
        ..hold()
        ..slide(-20, -20);
      expect(rig.record.value.progress.dictate, greaterThan(0));
      rig.slide(-46, -46);
      expect(rig.phase, isA<RecordPhase$DictatingLocked>());
      expect(rig.takes, isEmpty);
    });

    check('without a recogniser the control is as it was', (async) {
      final rig = ChatRecordRig(
        async,
        kinds: const {RecordKind.voice},
        capabilities: denying(voice: true),
      );
      expect(rig.record.value.dictation, RecordDictationOffer.none);
      expect(rig.record.value.isForbidden, isTrue);
      rig
        ..down()
        ..wait(200)
        ..up();
      expect(rig.phase, isA<RecordPhase$Idle>());
      expect(rig.feedback.denials, isNotEmpty);
    });
  });

  group('the preview', () {
    check('is played, held, sought and cut through the session', (async) {
      final rig = ChatRecordRig(async)..preview(seconds: 10);
      rig.record.playPreview();
      expect(rig.playback!.isPlaying, isTrue);
      rig.record.pausePreview();
      expect(rig.playback!.isPlaying, isFalse);
      rig.record.togglePreview();
      expect(rig.playback!.isPlaying, isTrue);
      rig.record.togglePreview();
      expect(rig.playback!.isPlaying, isFalse);
      rig.record.seekPreview(const Duration(seconds: 4));
      expect(rig.playback!.position, const Duration(seconds: 4));
      const kept = RecordTrim(Duration(seconds: 2), Duration(seconds: 6));
      rig.record.trim(kept);
      expect(rig.take!.trim, kept);
    });

    check("another chat's is left alone", (async) {
      final rig = ChatRecordRig(async)..preview(seconds: 10);
      final other = rig.open('other')
        ..playPreview()
        ..seekPreview(const Duration(seconds: 4))
        ..trim(const RecordTrim(Duration.zero, Duration(seconds: 2)));
      expect(rig.playback!.isPlaying, isFalse);
      expect(rig.playback!.position, Duration.zero);
      expect(rig.take!.trim, isNull);
      expect(other.value.panel, ChatRecordPanel.none);
    });

    check('uncut, recording goes on from it with no question', (async) {
      final rig = ChatRecordRig(async)..preview(seconds: 10);
      rig.record.tap(RecordButton.pause);
      async.flushMicrotasks();
      expect(rig.questions, isEmpty);
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
    });

    check('cut, going on is asked about once', (async) {
      final rig = ChatRecordRig(async)..preview(seconds: 10);
      const kept = RecordTrim(Duration(seconds: 2), Duration(seconds: 6));
      rig
        ..answer = false
        ..record.trim(kept)
        ..record.tap(RecordButton.pause);
      async.flushMicrotasks();
      expect(rig.questions, [ChatRecordQuestion.trim]);
      expect(rig.phase, isA<RecordPhase$Preview>());
      expect(rig.take!.trim, kept);

      // A no is no lesson: it is asked again.
      rig
        ..answer = true
        ..record.tap(RecordButton.pause);
      async.flushMicrotasks();
      expect(rig.questions, hasLength(2));
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());

      rig.session.record(const Duration(seconds: 5));
      rig.record.tap(RecordButton.pause);
      async.flushMicrotasks();
      rig.record
        ..trim(kept)
        ..tap(RecordButton.pause);
      async.flushMicrotasks();
      expect(rig.questions, hasLength(2));
      expect(rig.phase, isA<RecordPhase$RecordingLocked>());
    });

    check('a burst of going on asks one question', (async) {
      final rig = ChatRecordRig(async)..preview(seconds: 10);
      rig
        ..answer = null
        ..record.trim(const RecordTrim(Duration.zero, Duration(seconds: 6)));
      for (var i = 0; i < 5; i++) {
        rig.record.tap(RecordButton.pause);
        async.flushMicrotasks();
      }
      expect(rig.questions, hasLength(1));
    });
  });

  group('a hint', () {
    check('is due as often as the platform shows it, and counted', (async) {
      final rig = ChatRecordRig(async);
      expect(
        [for (var i = 0; i < 5; i++) rig.record.takeHint(RecordHint.lock)],
        [true, true, true, false, false],
      );
      expect(rig.hints, {RecordHint.lock: 3});
      expect(rig.record.isHintDue(RecordHint.lock), isFalse);
      expect(rig.record.isHintDue(RecordHint.viewOnce), isTrue);
      expect(rig.hints, {RecordHint.lock: 3});
      expect([
        for (var i = 0; i < 9; i++) rig.record.takeHint(RecordHint.hold),
      ], everyElement(isTrue));
    });

    check('goes on from the count the host kept', (async) {
      final rig = ChatRecordRig(async)..hints[RecordHint.lock] = 2;
      expect(rig.record.takeHint(RecordHint.lock), isTrue);
      expect(rig.record.takeHint(RecordHint.lock), isFalse);
    });

    check('about the pause is learnt by going on from the preview', (async) {
      final rig = ChatRecordRig(async)..preview(seconds: 10);
      expect(rig.record.isHintDue(RecordHint.pause), isTrue);
      rig.record.tap(RecordButton.pause);
      async.flushMicrotasks();
      expect(rig.hints[RecordHint.pause], 3);
      expect(rig.record.isHintDue(RecordHint.pause), isFalse);
    });
  });

  check('disposed it holds nothing and tells nobody', (async) {
    final rig = ChatRecordRig(async);
    var heard = 0;
    rig.record
      ..addListener(() => heard++)
      ..dispose()
      ..dispose();
    heard = 0;
    rig
      ..tapButton()
      ..record.activate()
      ..record.enter();
    async.flushMicrotasks();
    expect(rig.record.start(), isFalse);
    expect(heard, 0);
    expect(rig.capabilities.isListenedTo, isFalse);
    expect(rig.desk.isOpen('chat'), isFalse);
    expect(async.pendingTimers, isEmpty);
  });
}
