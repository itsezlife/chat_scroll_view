/// A view-once item from its tap to its end, without a widget: what opens it,
/// what closes it, when its content goes and who hears of it.
///
/// **Seam:** `ViewOnceController` over the fake player backend, arbiter and
/// device. The table is `view-once-table.md`; test names carry its ids.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'view_once_rig.dart';

const Map<String, ViewOncePolicy> _own = {
  'android': ViewOncePolicy.android,
  'ios': ViewOncePolicy.ios,
  'desktop': ViewOncePolicy.desktop,
};

void main() {
  /// Opens [request] and lets it start.
  ViewOnceRig opened(
    FakeAsync async,
    ViewOncePolicy policy, {
    ViewOnceRequest? request,
    ContentOpenedPolicy moments = ContentOpenedPolicy.android,
    bool autoPrepare = true,
    ViewOnceHintStore? hints,
  }) {
    final rig = ViewOnceRig(
      policy: policy,
      opened: moments,
      autoPrepare: autoPrepare,
      hints: hints,
    );
    unawaited(rig.once.open(request ?? ViewOnceRig.request()));
    async.flushMicrotasks();
    return rig;
  }

  ViewOnceRefusal? refusalOf(
    FakeAsync async,
    ViewOnceRig rig,
    ViewOnceRequest request,
  ) {
    ViewOnceRefusal? refusal;
    unawaited(
      rig.once.open(request).then((it) {
        if (it case ViewOnceOpening$Refused(:final reason)) refusal = reason;
      }),
    );
    async.flushMicrotasks();
    return refusal;
  }

  group('opening', () {
    test('V-43, P-65 web: nothing opens, it plays elsewhere', () {
      fakeAsync((async) {
        final rig = ViewOnceRig(policy: ViewOncePolicy.web);
        expect(
          refusalOf(async, rig, ViewOnceRig.request()),
          ViewOnceRefusal.elsewhereOnly,
        );
        expect(rig.once.value, isA<ViewOnceState$Closed>());
        expect(rig.backend.created, isEmpty);
      });
    });

    for (final MapEntry(key: name, value: policy) in _own.entries) {
      test('V-43, P-65 $name: it plays by a player of its own', () {
        fakeAsync((async) {
          final rig = opened(async, policy);
          expect(rig.phase, ViewOncePhase.playing);
          expect(rig.engine.state.value.playing, isTrue);
          expect(rig.engine.use.hasPicture, isFalse);
          expect(rig.engine.use.playsInBackground, isTrue);
          expect(rig.sound.claim.kind, policy.voiceSound);
          expect(rig.sound.outputId, rig.engine.soundOutput);
        });
      });

      test('V-43, P-65 $name: a round video has a picture and its claim', () {
        fakeAsync((async) {
          final rig = opened(
            async,
            policy,
            request: ViewOnceRig.request(isRound: true),
          );
          expect(rig.engine.use.hasPicture, isTrue);
          expect(rig.sound.claim.kind, policy.roundSound);
        });
      });

      test('V-43, P-67 $name: a burst of taps opens it once', () {
        fakeAsync((async) {
          final rig = ViewOnceRig(policy: policy);
          final came = <ViewOnceOpening>[];
          for (var tap = 0; tap < 5; tap++) {
            unawaited(rig.once.open(ViewOnceRig.request()).then(came.add));
          }
          async.flushMicrotasks();
          unawaited(
            rig.once.open(ViewOnceRig.request(message: 2)).then(came.add),
          );
          async.flushMicrotasks();
          expect(came.whereType<ViewOnceOpening$Opened>(), hasLength(1));
          expect(came.whereType<ViewOnceOpening$Ignored>(), hasLength(5));
          expect(rig.backend.created, hasLength(1));
          expect(rig.arbiter.handles, hasLength(1));
        });
      });

      for (final isIncoming in [true, false]) {
        test('V-43, P-67 $name: with the sound off, '
            '${isIncoming ? 'incoming' : 'outgoing'}', () {
          fakeAsync((async) {
            final rig = ViewOnceRig(policy: policy)..device.volume = 0;
            final refusal = refusalOf(
              async,
              rig,
              ViewOnceRig.request(isIncoming: isIncoming),
            );
            final refuses = name == 'android' && isIncoming;
            expect(refusal, refuses ? ViewOnceRefusal.soundOff : null);
            expect(rig.device.volumeShown, refuses ? 1 : 0);
            expect(rig.backend.created, hasLength(refuses ? 0 : 1));
          });
        });
      }

      test('V-43, P-67 $name: while the screen is recorded', () {
        fakeAsync((async) {
          final rig = ViewOnceRig(policy: policy)
            ..device.isScreenRecorded = true;
          final refusal = refusalOf(async, rig, ViewOnceRig.request());
          expect(
            refusal,
            name == 'ios' ? ViewOnceRefusal.screenRecorded : null,
          );
        });
      });

      test('V-43, P-67 $name: the device guards the open surface', () {
        fakeAsync((async) {
          final rig = opened(async, policy);
          expect(rig.device.guarded, (
            isHidden: name != 'ios',
            staysAwake: name != 'desktop',
          ));
          rig.once
            ..close()
            ..left();
          expect(rig.device.guarded, isNull);
          expect(rig.device.isHeard, isFalse);
        });
      });

      for (final hides in [true, false]) {
        test('$name: a host ${hides ? 'blocks' : 'allows'} screen capture', () {
          fakeAsync((async) {
            final rig = opened(
              async,
              policy.copyWith(hidesFromScreenshots: hides),
            );
            expect(rig.device.guarded?.isHidden, hides);
          });
        });
      }
    }

    for (final (reason, refusal) in [
      (SoundRefusal.callInProgress, ViewOnceRefusal.callActive),
      (SoundRefusal.microphoneTaken, ViewOnceRefusal.microphoneTaken),
      (SoundRefusal.activationFailed, ViewOnceRefusal.activationFailed),
    ]) {
      test('V-43 a sound refused by ${reason.name} opens nothing and spends '
          'nothing', () {
        fakeAsync((async) {
          final rig = ViewOnceRig()..arbiter.refuseNext = reason;
          expect(refusalOf(async, rig, ViewOnceRig.request()), refusal);
          expect(rig.once.value, isA<ViewOnceState$Closed>());
          expect(rig.spent, isEmpty);
          expect(rig.marked, isEmpty);
          expect(rig.backend.live, isEmpty);
          // It can be tried again.
          expect(refusalOf(async, rig, ViewOnceRig.request()), isNull);
          expect(rig.phase, ViewOncePhase.playing);
        });
      });
    }
  });

  group('opened and spent', () {
    test('V-43, V-24 it tells each moment of its play', () {
      for (final (moments, whenAsked, whenPlaying) in [
        (ContentOpenedPolicy.android, true, true),
        (ContentOpenedPolicy.ios, false, true),
        (ContentOpenedPolicy.desktop, false, true),
      ]) {
        fakeAsync((async) {
          final rig = opened(
            async,
            ViewOncePolicy.android,
            moments: moments,
            autoPrepare: false,
          );
          expect(rig.marked, whenAsked ? [1] : isEmpty);
          expect(rig.phase, ViewOncePhase.loading);
          rig.engine.completePrepare();
          async.flushMicrotasks();
          expect(rig.marked, whenPlaying ? [1] : isEmpty);
        });
      }
    });

    for (final MapEntry(key: name, value: policy) in _own.entries) {
      test('V-43, P-68 $name: an incoming one is spent once', () {
        fakeAsync((async) {
          final rig = opened(async, policy);
          expect(rig.spent, hasLength(name == 'ios' ? 1 : 0));
          rig.once.close();
          expect(rig.spent, hasLength(1));
          expect(
            rig.once.value,
            isA<ViewOnceState$Leaving>().having(
              (it) => it.isSpent,
              'isSpent',
              isTrue,
            ),
          );
          rig.once.left();
          expect(rig.spent, hasLength(1));
        });
      });

      test('V-43, P-68 $name: an outgoing one is never spent', () {
        fakeAsync((async) {
          final rig = opened(
            async,
            policy,
            request: ViewOnceRig.request(isIncoming: false),
          );
          rig.engine.advance(const Duration(seconds: 11));
          expect(rig.end, ViewOnceEnd.finished);
          expect((rig.once.value as ViewOnceState$Leaving).isSpent, isFalse);
          rig.once.left();
          expect(rig.spent, isEmpty);
        });
      });

      test('P-68 $name: the user\'s own is not opened by it, unless the policy '
          'counts it', () {
        for (final (counts, opens) in const [
          (ViewOnceSide.incoming, false),
          (ViewOnceSide.both, true),
        ]) {
          fakeAsync((async) {
            final rig = opened(
              async,
              policy.copyWith(counts: counts),
              request: ViewOnceRig.request(isIncoming: false),
            );
            rig.engine.advance(const Duration(seconds: 11));
            async.flushMicrotasks();
            final leaving = rig.once.value as ViewOnceState$Leaving;
            expect(leaving.isSpent, opens);
            expect(rig.spent, hasLength(opens ? 1 : 0));
            expect(rig.marked, opens ? isNotEmpty : isEmpty);
          });
        }
      });

      test('V-43, P-68 $name: it closes at its end', () {
        fakeAsync((async) {
          final rig = opened(async, policy);
          rig.engine.advance(const Duration(seconds: 11));
          expect(rig.end, ViewOnceEnd.finished);
          expect(rig.spent, hasLength(1));
        });
      });

      test('V-43, P-68 $name: one longer than its message says is heard to its '
          'own end', () {
        fakeAsync((async) {
          final rig = ViewOnceRig(
            policy: policy,
            length: const Duration(seconds: 14),
          );
          unawaited(rig.once.open(ViewOnceRig.request()));
          async.flushMicrotasks();
          final engine = rig.engine..advance(const Duration(seconds: 12));
          expect(rig.phase, ViewOncePhase.playing);

          engine.advance(const Duration(seconds: 3));
          expect(rig.end, ViewOnceEnd.finished);
          // Its last sounds may still be on their way out.
          expect(engine.state.value.playing, isTrue);
          expect(engine.isDisposed, isFalse);
          rig.once.left();
          expect(engine.isDisposed, isTrue);
        });
      });

      test('V-43 $name: one that cannot be read closes with the reason and is '
          'not spent', () {
        fakeAsync((async) {
          final rig = opened(async, policy, autoPrepare: false);
          rig.engine.fail(StateError('broken'));
          expect(
            rig.once.value,
            isA<ViewOnceState$Leaving>()
                .having((it) => it.end, 'end', ViewOnceEnd.failed)
                .having((it) => it.isSpent, 'isSpent', isFalse)
                .having(
                  (it) => it.refusal,
                  'refusal',
                  ViewOnceRefusal.unplayable,
                ),
          );
          expect(rig.spent, isEmpty);
        });
      });
    }

    test('V-43 a message that goes closes it and spends nothing more', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.android);
        rig.once.gone();
        expect(rig.end, ViewOnceEnd.gone);
        expect(rig.spent, isEmpty);
      });
    });
  });

  group('closing', () {
    test('A-13 the sound is given back when the surface has left', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.android);
        final engine = rig.engine;
        rig.once.close();
        expect(engine.state.value.playing, isFalse);
        expect(rig.sound.isOver, isFalse);
        rig.once.left();
        expect(rig.sound.isOver, isTrue);
        expect(engine.isDisposed, isTrue);
        expect(rig.once.value, isA<ViewOnceState$Closed>());
      });
    });

    test('while it leaves nothing opens, closes or asks', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.android);
        rig.once.close();
        final leaving = rig.once.value;
        rig.once
          ..close()
          ..back()
          ..pressOutside()
          ..gone();
        unawaited(rig.once.open(ViewOnceRig.request(message: 2)));
        async.flushMicrotasks();
        expect(rig.once.value, leaving);
        expect(rig.backend.created, hasLength(1));
      });
    });

    for (final MapEntry(key: name, value: policy) in _own.entries) {
      for (final isIncoming in [true, false]) {
        final side = isIncoming ? 'incoming' : 'outgoing';
        test('V-43, P-67 $name: back, $side', () {
          fakeAsync((async) {
            final rig = opened(
              async,
              policy,
              request: ViewOnceRig.request(isIncoming: isIncoming),
            );
            rig.once.back();
            if (name != 'android' || !isIncoming) {
              expect(rig.end, ViewOnceEnd.closed);
              return;
            }
            bool asks() => (rig.once.value as ViewOnceState$Shown).isAsking;
            expect(asks(), isTrue);
            expect(rig.phase, ViewOncePhase.playing);
            rig.once.back();
            expect(asks(), isFalse);
            rig.once
              ..back()
              ..keepPlaying();
            expect(asks(), isFalse);
            rig.once
              ..back()
              ..close();
            expect(rig.end, ViewOnceEnd.closed);
            expect(rig.spent, hasLength(1));
          });
        });

        test('V-43, P-67 $name: a press outside, $side', () {
          fakeAsync((async) {
            final rig = opened(
              async,
              policy,
              request: ViewOnceRig.request(isIncoming: isIncoming),
            );
            rig.once.pressOutside();
            final closes = switch (name) {
              'android' => !isIncoming,
              'ios' => true,
              _ => false,
            };
            expect(rig.end, closes ? ViewOnceEnd.closed : null);
          });
        });
      }

      for (final isPersonal in [true, false]) {
        test('V-43, P-67 $name: a screenshot in a '
            '${isPersonal ? 'personal chat' : 'group'}', () {
          fakeAsync((async) {
            final rig = opened(
              async,
              policy,
              request: ViewOnceRig.request(isPersonal: isPersonal),
            );
            rig.device.takeScreenshot();
            final closes = name == 'ios' && isPersonal;
            expect(rig.end, closes ? ViewOnceEnd.screenshot : null);
          });
        });

        test('V-43, P-67 $name: a recording of the screen that begins in a '
            '${isPersonal ? 'personal chat' : 'group'}', () {
          fakeAsync((async) {
            final rig = opened(
              async,
              policy,
              request: ViewOnceRig.request(isPersonal: isPersonal),
            );
            rig.device.startRecording();
            final closes = name == 'ios' && isPersonal;
            expect(rig.end, closes ? ViewOnceEnd.screenshot : null);
          });
        });
      }
    }
  });

  group('the sound', () {
    test('it waits for the holder before it, then plays', () {
      fakeAsync((async) {
        final rig = ViewOnceRig();
        final music = rig.arbiter.file(const SoundClaim(SoundKind.music));
        unawaited(rig.once.open(ViewOnceRig.request()));
        async.flushMicrotasks();
        expect(rig.engine.state.value.playing, isFalse);
        music.answer(SoundAnswer.done);
        expect(rig.engine.state.value.playing, isTrue);
      });
    });

    test('another sound that takes its place closes it', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.desktop);
        rig.sound.give(const SoundVerdict.stop());
        expect(rig.end, ViewOnceEnd.stopped);
        expect(rig.sound.answers, [SoundAnswer.done]);
        expect(rig.spent, hasLength(1));
      });
    });

    test('a call holds it, and it goes on after', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.android);
        rig.sound.give(
          const SoundVerdict.pause(after: SoundAfter.comesBackPlaying),
        );
        expect(rig.phase, ViewOncePhase.held);
        expect(rig.engine.state.value.playing, isFalse);
        expect(rig.sound.answers, [SoundAnswer.done]);
        // The sound is not free: nothing to go on with.
        rig.once.resume();
        expect(rig.phase, ViewOncePhase.held);
        rig.sound.give(const SoundVerdict.goOn());
        expect(rig.phase, ViewOncePhase.playing);
      });
    });

    test('one whose place is back paused goes on by a press', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.ios);
        rig.sound
          ..give(const SoundVerdict.pause(after: SoundAfter.comesBackPaused))
          ..give(const SoundVerdict.goOn(playing: false));
        expect(rig.phase, ViewOncePhase.held);
        rig.once.resume();
        expect(rig.phase, ViewOncePhase.playing);
        expect(rig.arbiter.handles, hasLength(1));
      });
    });

    test('one that lost its place files anew, and stays held when that is '
        'refused', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.ios);
        rig.sound.give(const SoundVerdict.pause());
        rig.arbiter.refuseNext = SoundRefusal.callInProgress;
        expect(rig.once.resume(), ViewOnceRefusal.callActive);
        expect(rig.phase, ViewOncePhase.held);
        expect(rig.once.resume(), isNull);
        expect(rig.phase, ViewOncePhase.playing);
      });
    });

    test('its level follows the verdict, and its output the claim', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.ios);
        rig.sound.give(
          const SoundVerdict.goOnAtLevel(
            0.2,
            fade: Duration(milliseconds: 100),
          ),
        );
        expect(rig.engine.state.value.volume, 0.2);
        expect(rig.engine.volumeOver, const Duration(milliseconds: 100));
        rig.sound.moveTo(const SoundOutput.earpiece());
        expect(rig.engine.output, const SoundOutput.earpiece());
      });
    });

    test('a platform that does not let it sound closes it unspent', () {
      fakeAsync((async) {
        final rig = ViewOnceRig()..backend.refusesNextPlay = true;
        unawaited(rig.once.open(ViewOnceRig.request()));
        async.flushMicrotasks();
        expect(
          (rig.once.value as ViewOnceState$Leaving).refusal,
          ViewOnceRefusal.activationFailed,
        );
        expect(rig.spent, isEmpty);
      });
    });
  });

  group('the hint', () {
    bool shows(ViewOnceRig rig) =>
        (rig.once.value as ViewOnceState$Shown).isHintShown;

    test('V-43, P-66 android: at once, for 3.5 s, not in the own chat', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.android);
        expect(shows(rig), isTrue);
        async.elapse(const Duration(milliseconds: 3499));
        expect(shows(rig), isTrue);
        async.elapse(const Duration(milliseconds: 1));
        expect(shows(rig), isFalse);
        rig.once.dispose();

        final own = opened(
          async,
          ViewOncePolicy.android,
          request: ViewOnceRig.request(isOwnChat: true),
        );
        expect(shows(own), isFalse);
        own.once.dispose();
      });
    });

    test(
      'V-43, P-66 ios: after 0.3 s for 3 s, twice for a kind and a side',
      () {
        fakeAsync((async) {
          final hints = ViewOnceHintStore$Memory();
          bool comes(ViewOnceRequest request) {
            final rig = opened(
              async,
              ViewOncePolicy.ios,
              request: request,
              hints: hints,
            );
            expect(shows(rig), isFalse);
            async.elapse(const Duration(milliseconds: 300));
            final came = shows(rig);
            async.elapse(const Duration(seconds: 3));
            expect(shows(rig), isFalse);
            rig.once.dispose();
            return came;
          }

          final voice = ViewOnceRig.request();
          expect(
            [comes(voice), comes(voice), comes(voice)],
            [true, true, false],
          );
          expect(comes(ViewOnceRig.request(isIncoming: false)), isTrue);
          expect(comes(ViewOnceRig.request(isRound: true)), isTrue);
        });
      },
    );

    test('V-43, P-66 desktop: as long as it is open', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.desktop);
        async.elapse(const Duration(minutes: 1));
        expect(shows(rig), isTrue);
        rig.once.dispose();
      });
    });

    test('a press on it takes it away', () {
      fakeAsync((async) {
        final rig = opened(async, ViewOncePolicy.android);
        rig.once.hideHint();
        expect(shows(rig), isFalse);
        rig.once.dispose();
      });
    });
  });

  test('a listener added twice hears a change once', () {
    fakeAsync((async) {
      final rig = opened(async, ViewOncePolicy.android);
      var heard = 0;
      void listener() => heard++;
      rig.once
        ..addListener(listener)
        ..addListener(listener)
        ..close();
      expect(heard, 1);
      rig.once
        ..removeListener(listener)
        ..left();
      expect(heard, 1);
      rig.once.dispose();
    });
  });

  test('after dispose nothing sounds, holds or answers', () {
    fakeAsync((async) {
      final rig = opened(async, ViewOncePolicy.android);
      final engine = rig.engine;
      rig.once.dispose();
      expect(engine.isDisposed, isTrue);
      expect(rig.sound.isOver, isTrue);
      expect(rig.device.guarded, isNull);
      rig.once
        ..close()
        ..left();
      unawaited(rig.once.open(ViewOnceRig.request()));
      async.flushMicrotasks();
      expect(rig.backend.created, hasLength(1));
      expect(async.pendingTimers, isEmpty);
      expect(rig.spent, isEmpty);
    });
  });
}
