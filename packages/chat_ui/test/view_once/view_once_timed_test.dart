/// A photo or a video that stays for some seconds once it is opened, from its
/// tap to its end, without a widget.
///
/// **Seam:** `ViewOnceController` over a clock of its own. The table is
/// `view-once-media-table.md`.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'view_once_rig.dart';

const Map<String, ViewOncePolicy> _own = {
  'android': ViewOncePolicy.android,
  'ios': ViewOncePolicy.ios,
  'desktop': ViewOncePolicy.desktop,
};

void main() {
  final start = DateTime.utc(2026);
  const three = MediaLifetime.seconds(3);
  const second = Duration(seconds: 1);

  // The clock starts with the fake time; [opened] is how long ago the item was
  // opened, null for one that was not.
  ViewOnceRig open(
    FakeAsync async,
    ViewOncePolicy policy, {
    ViewOnceKind kind = ViewOnceKind.photo,
    bool isIncoming = true,
    Duration? opened,
  }) {
    final rig = ViewOnceRig(
      policy: policy,
      now: () => start.add(async.elapsed),
    );
    unawaited(
      rig.once.open(
        ViewOnceRig.request(
          kind: kind,
          isIncoming: isIncoming,
          lifetime: three,
          countdown: switch (opened) {
            final ago? => MediaCountdown.of(
              three,
              openedAt: start.subtract(ago),
            ),
            null => null,
          },
        ),
      ),
    );
    async.flushMicrotasks();
    return rig;
  }

  bool? isSpent(ViewOnceRig rig) => switch (rig.once.value) {
    ViewOnceState$Leaving(:final isSpent) => isSpent,
    _ => null,
  };

  for (final MapEntry(key: name, value: policy) in _own.entries) {
    test('$name: the time of a photo starts as its picture is there, and it '
        'closes and is spent at the end', () {
      fakeAsync((async) {
        final rig = open(async, policy);
        async.elapse(second * 5);
        expect(rig.once.countdown, isNull);
        expect(rig.phase, ViewOncePhase.loading);

        rig.once.arrived();
        final countdown = MediaCountdown(
          endsAt: start.add(second * 8),
          total: second * 3,
        );
        expect(rig.once.countdown, countdown);
        expect(rig.counting, [countdown]);
        async.flushMicrotasks();
        expect(rig.marked, [1]);
        async.elapse(second * 1.5);
        expect(rig.once.progress, closeTo(0.5, 1e-6));
        expect(rig.phase, ViewOncePhase.playing);
        async.elapse(second * 1.5);
        expect(rig.end, ViewOnceEnd.expired);
        expect(isSpent(rig), isTrue);
        expect(rig.spent, hasLength(1));
        rig.once.dispose();
      });
    });

    test('$name: closed before the end it keeps its content', () {
      fakeAsync((async) {
        final rig = open(async, policy);
        rig.once.arrived();
        async.elapse(second);
        expect(rig.once.spendsAtClose, isFalse);
        rig.once.close();
        expect(rig.end, ViewOnceEnd.closed);
        expect(isSpent(rig), isFalse);
        rig.once.left();
        async.elapse(second * 10);
        expect(rig.spent, isEmpty);
        expect(rig.once.value, isA<ViewOnceState$Closed>());
        rig.once.dispose();
      });
    });

    test('$name: opened again it goes on with the time it has', () {
      fakeAsync((async) {
        final rig = open(async, policy, opened: second * 2);
        expect(rig.once.countdown?.endsAt, start.add(second));
        rig.once.arrived();
        expect(rig.counting, isEmpty);
        expect(rig.once.countdown?.endsAt, start.add(second));
        async.elapse(second);
        expect(rig.end, ViewOnceEnd.expired);
        rig.once.dispose();
      });
    });

    test('$name: one whose time is over does not open', () {
      fakeAsync((async) {
        final rig = open(async, policy, opened: second * 3);
        expect(rig.once.value, isA<ViewOnceState$Closed>());
        expect(rig.device.guarded, isNull);
        rig.once.dispose();
      });
    });

    test('$name: the one who sent it starts no time, and sees it go when the '
        'other one\'s is over', () {
      fakeAsync((async) {
        final waits = open(async, policy, isIncoming: false);
        waits.once.arrived();
        async.elapse(second * 30);
        expect(waits.phase, ViewOncePhase.playing);
        expect(waits.once.countdown, isNull);
        expect(waits.counting, isEmpty);
        waits.once.dispose();
      });
      fakeAsync((async) {
        final runs = open(async, policy, isIncoming: false, opened: second);
        runs.once.arrived();
        async.elapse(second * 2);
        expect(runs.end, ViewOnceEnd.expired);
        expect(isSpent(runs), isTrue);
        runs.once.dispose();
      });
    });

    test('$name: nobody is told that it is seen once, a press on the mark '
        'neither', () {
      fakeAsync((async) {
        final rig = open(async, policy);
        bool tells() => switch (rig.once.value) {
          ViewOnceState$Shown(:final isHintShown) => isHintShown,
          _ => false,
        };
        rig.once.arrived();
        async.elapse(second);
        expect(tells(), isFalse);
        rig.once.toggleHint();
        expect(tells(), isFalse);
        rig.once.dispose();
      });
    });
  }

  group('a video of ten seconds that stays for three', () {
    test('android: it is played through first', () {
      fakeAsync((async) {
        final rig = open(
          async,
          ViewOncePolicy.android,
          kind: ViewOnceKind.video,
        );
        rig.once.arrived();
        expect(rig.once.isOverdue, isFalse);
        async.elapse(second * 9);
        expect(rig.phase, ViewOncePhase.playing);
        expect(rig.once.isOverdue, isTrue);
        expect(rig.once.progress, 1);
        expect(rig.once.spendsAtClose, isTrue);
        rig.once.playedThrough();
        expect(rig.end, ViewOnceEnd.expired);
        expect(rig.spent, hasLength(1));
        rig.once.dispose();
      });
    });

    test('android: played through before the end, it closes at the end', () {
      fakeAsync((async) {
        final rig = open(
          async,
          ViewOncePolicy.android,
          kind: ViewOnceKind.video,
        );
        rig.once.arrived();
        async.elapse(second * 2);
        rig.once.playedThrough();
        expect(rig.phase, ViewOncePhase.playing);
        async.elapse(second);
        expect(rig.end, ViewOnceEnd.expired);
        rig.once.dispose();
      });
    });

    test('android: closed after the end it is spent', () {
      fakeAsync((async) {
        final rig = open(
          async,
          ViewOncePolicy.android,
          kind: ViewOnceKind.video,
        );
        rig.once.arrived();
        async.elapse(second * 5);
        rig.once.close();
        expect(rig.end, ViewOnceEnd.closed);
        expect(isSpent(rig), isTrue);
        expect(rig.spent, hasLength(1));
        rig.once.dispose();
      });
    });

    test('ios: its own length is its time where it is opened', () {
      fakeAsync((async) {
        final rig = open(async, ViewOncePolicy.ios, kind: ViewOnceKind.video);
        rig.once.arrived();
        expect(rig.counting.single.total, second * 10);
        async.elapse(second * 9);
        expect(rig.phase, ViewOncePhase.playing);
        async.elapse(second);
        expect(rig.end, ViewOnceEnd.expired);
        rig.once.dispose();
      });
    });

    test('desktop: it closes wherever it is', () {
      fakeAsync((async) {
        final rig = open(
          async,
          ViewOncePolicy.desktop,
          kind: ViewOnceKind.video,
        );
        rig.once.arrived();
        async.elapse(second * 3);
        expect(rig.end, ViewOnceEnd.expired);
        rig.once.dispose();
      });
    });
  });
}
