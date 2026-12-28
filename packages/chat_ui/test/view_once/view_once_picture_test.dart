/// A photo or a video opened once, from its tap to its end, without a widget:
/// the viewer shows it, the controller keeps its rules.
///
/// **Seam:** `ViewOnceController` over the fake player backend, arbiter and
/// device. The table is `view-once-media-table.md`.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'view_once_rig.dart';

const Map<String, ViewOncePolicy> _own = {
  'android': ViewOncePolicy.android,
  'ios': ViewOncePolicy.ios,
  'desktop': ViewOncePolicy.desktop,
};

const List<ViewOnceKind> _pictures = [ViewOnceKind.photo, ViewOnceKind.video];

void main() {
  (ViewOnceRig, ViewOnceOpening?) open(
    FakeAsync async,
    ViewOncePolicy policy, {
    ViewOnceRequest? request,
    ViewOnceHintStore? hints,
    void Function(ViewOnceRig rig)? before,
  }) {
    final rig = ViewOnceRig(policy: policy, hints: hints);
    before?.call(rig);
    ViewOnceOpening? opening;
    unawaited(
      rig.once
          .open(request ?? ViewOnceRig.request(kind: ViewOnceKind.photo))
          .then((it) => opening = it),
    );
    async.flushMicrotasks();
    return (rig, opening);
  }

  bool tells(ViewOnceRig rig) => switch (rig.once.value) {
    ViewOnceState$Shown(:final isHintShown) => isHintShown,
    _ => false,
  };

  for (final MapEntry(key: name, value: policy) in _own.entries) {
    for (final kind in _pictures) {
      final incoming = ViewOnceRig.request(kind: kind);
      final sent = ViewOnceRig.request(kind: kind, isIncoming: false);

      test('$name, ${kind.name}: it takes no player and no sound of its own, '
          'and guards the screen', () {
        fakeAsync((async) {
          final (rig, opening) = open(async, policy, request: incoming);
          expect(opening, isA<ViewOnceOpening$Opened>());
          expect(rig.backend.created, isEmpty);
          expect(rig.arbiter.handles, isEmpty);
          expect(rig.phase, ViewOncePhase.loading);
          expect(rig.device.guarded, (
            isHidden: policy.hidesFromScreenshots,
            staysAwake: policy.keepsAwake,
          ));
          rig.once.dispose();
          expect(rig.device.guarded, isNull);
        });
      });

      test('$name, ${kind.name}: seen, it is opened once and spent once as '
          'the viewer closes', () {
        fakeAsync((async) {
          final (rig, _) = open(async, policy, request: incoming);
          expect(rig.marked, isEmpty);
          rig.once.arrived();
          async.elapse(const Duration(seconds: 5));
          expect(rig.phase, ViewOncePhase.playing);
          expect(rig.marked, [1]);
          expect(rig.spent, isEmpty);
          rig.once
            ..arrived()
            ..close();
          expect(
            rig.once.value,
            isA<ViewOnceState$Leaving>().having(
              (it) => it.isSpent,
              'isSpent',
              isTrue,
            ),
          );
          rig.once.left();
          async.elapse(const Duration(seconds: 5));
          expect(rig.once.value, isA<ViewOnceState$Closed>());
          expect(rig.marked, [1]);
          expect(rig.spent, [incoming]);
          rig.once.dispose();
        });
      });

      test('$name, ${kind.name}: closed before its picture came, it is not '
          'spent', () {
        fakeAsync((async) {
          final (rig, _) = open(async, policy, request: incoming);
          rig.once
            ..close()
            ..left();
          async.elapse(const Duration(seconds: 5));
          expect(rig.spent, isEmpty);
          expect(rig.marked, isEmpty);
          rig.once.dispose();
        });
      });

      test('$name, ${kind.name}: the one who sent it looks as often as they '
          'like', () {
        fakeAsync((async) {
          final (rig, _) = open(async, policy, request: sent);
          rig.once
            ..arrived()
            ..close()
            ..left();
          async.elapse(const Duration(seconds: 5));
          expect(rig.spent, isEmpty);
          expect(rig.marked, isEmpty);
          rig.once.dispose();
        });
      });

      test('$name, ${kind.name}: a back closes it without a question', () {
        fakeAsync((async) {
          final (rig, _) = open(async, policy, request: incoming);
          rig.once
            ..arrived()
            ..back();
          expect(rig.end, ViewOnceEnd.closed);
          rig.once.dispose();
        });
      });

      test('$name, ${kind.name}: it stays when its message goes', () {
        fakeAsync((async) {
          final (rig, _) = open(async, policy, request: incoming);
          rig.once
            ..arrived()
            ..gone();
          expect(rig.phase, ViewOncePhase.playing);
          rig.once.dispose();
        });
      });

      test('$name, ${kind.name}: a screenshot does not close it', () {
        fakeAsync((async) {
          final (rig, _) = open(async, policy, request: incoming);
          rig.once.arrived();
          rig.device.takeScreenshot();
          expect(rig.phase, ViewOncePhase.playing);
          rig.once.dispose();
        });
      });

      test('$name, ${kind.name}: it opens with the sound off', () {
        fakeAsync((async) {
          final (rig, opening) = open(
            async,
            policy,
            request: incoming,
            before: (rig) => rig.device.volume = 0,
          );
          expect(opening, isA<ViewOnceOpening$Opened>());
          rig.once.dispose();
        });
      });
    }

    test('$name: a burst of taps opens one', () {
      fakeAsync((async) {
        final (rig, _) = open(async, policy);
        final came = <ViewOnceOpening>[];
        for (var tap = 0; tap < 4; tap++) {
          unawaited(
            rig.once
                .open(ViewOnceRig.request(kind: ViewOnceKind.video, message: 2))
                .then(came.add),
          );
        }
        async.flushMicrotasks();
        expect(came, everyElement(isA<ViewOnceOpening$Ignored>()));
        expect(rig.once.value.request?.kind, ViewOnceKind.photo);
        rig.once.dispose();
      });
    });
  }

  test('ios: refused while the screen is recorded', () {
    fakeAsync((async) {
      final (rig, opening) = open(
        async,
        ViewOncePolicy.ios,
        before: (rig) => rig.device.isScreenRecorded = true,
      );
      expect(
        opening,
        const ViewOnceOpening.refused(ViewOnceRefusal.screenRecorded),
      );
      rig.once.dispose();
    });
  });

  test('web: it opens elsewhere', () {
    fakeAsync((async) {
      final (rig, opening) = open(async, ViewOncePolicy.web);
      expect(
        opening,
        const ViewOnceOpening.refused(ViewOnceRefusal.elsewhereOnly),
      );
      rig.once.dispose();
    });
  });

  test('a host may close it as its message goes', () {
    fakeAsync((async) {
      final (rig, _) = open(
        async,
        ViewOncePolicy.android.copyWith(
          picture: const ViewOncePictureRules(closesWhenGone: true),
        ),
      );
      rig.once
        ..arrived()
        ..gone();
      expect(rig.end, ViewOnceEnd.gone);
      rig.once.dispose();
    });
  });

  group('the hint', () {
    for (final (policy, times, stays) in const [
      (ViewOncePolicy.android, 3, Duration(milliseconds: 3500)),
      (ViewOncePolicy.ios, 2, Duration(seconds: 3)),
    ]) {
      test('comes by itself $times times, once the picture is there', () {
        fakeAsync((async) {
          final hints = ViewOnceHintStore$Memory();
          bool comes() {
            final (rig, _) = open(async, policy, hints: hints);
            expect(tells(rig), isFalse);
            rig.once.arrived();
            async.elapse(const Duration(milliseconds: 1));
            final came = tells(rig);
            async.elapse(stays);
            expect(tells(rig), isFalse);
            rig.once.dispose();
            return came;
          }

          expect(
            [for (var time = 0; time <= times; time++) comes()],
            [for (var time = 0; time <= times; time++) time < times],
          );
        });
      });
    }

    test('a press on the mark brings it and takes it away', () {
      fakeAsync((async) {
        final hints = ViewOnceHintStore$Memory();
        for (var time = 0; time < 3; time++) {
          hints.shown(kind: ViewOnceKind.photo, isIncoming: true);
        }
        final (rig, _) = open(async, ViewOncePolicy.android, hints: hints);
        rig.once.arrived();
        async.elapse(const Duration(seconds: 1));
        expect(tells(rig), isFalse);
        rig.once.toggleHint();
        expect(tells(rig), isTrue);
        rig.once.toggleHint();
        expect(tells(rig), isFalse);
        rig.once.toggleHint();
        async.elapse(const Duration(milliseconds: 3600));
        expect(tells(rig), isFalse);
        rig.once.dispose();
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('desktop: it stays', () {
      fakeAsync((async) {
        final (rig, _) = open(async, ViewOncePolicy.desktop);
        rig.once.arrived();
        async.elapse(const Duration(minutes: 1));
        expect(tells(rig), isTrue);
        rig.once.dispose();
      });
    });
  });
}
