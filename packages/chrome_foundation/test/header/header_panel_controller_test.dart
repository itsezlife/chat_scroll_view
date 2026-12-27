/// The header panel stack without widgets: its one height, and where its
/// rows are as they come, go and stand in for each other.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

HeaderPanelRow _row(
  HeaderPanelKind kind,
  double? extent, {
  Duration leaveHold = Duration.zero,
}) => HeaderPanelRow(
  id: kind.name,
  kind: kind,
  extent: extent,
  leaveHold: leaveHold,
  builder: (_) => const SizedBox(),
);

final _pinned = _row(HeaderPanelKind.pinned, 48);
final _playing = _row(HeaderPanelKind.playing, 36);
final _call = _row(HeaderPanelKind.call, 40);

void main() {
  // No padding, so a height is the rows' alone.
  final policy = HeaderPanelPolicy.androidChat.copyWith(
    padding: EdgeInsets.zero,
  );
  late HeaderPanelController stack;
  late List<double> heights;

  void open(
    WidgetTester tester,
    List<HeaderPanelRow> rows, [
    HeaderPanelPolicy? rules,
  ]) {
    stack = HeaderPanelController(
      vsync: tester,
      policy: rules ?? policy,
      rows: rows,
    );
    heights = [];
    stack.height.addListener(() => heights.add(stack.height.value));
  }

  HeaderPanelSlot slot(HeaderPanelRow row) =>
      stack.slots.singleWhere((slot) => slot.row.id == row.id);

  testWidgets('a listener added twice hears once, and one that left nothing', (
    tester,
  ) async {
    open(tester, [_pinned]);
    var heard = 0;
    void listener() => heard++;
    stack
      ..addListener(listener)
      ..addListener(listener)
      ..update([], animate: false);
    expect(heard, 1);
    stack
      ..removeListener(listener)
      ..update([_pinned], animate: false);
    expect(heard, 1);
    stack.dispose();
  });

  testWidgets('the rows\' room holds from a row\'s coming to the end of its '
      'going, never under the height', (tester) async {
    open(tester, []);
    expect(stack.rowsRoom, 0);
    for (final (rows, rest) in [
      ([_playing], 36.0),
      (const <HeaderPanelRow>[], 0.0),
    ]) {
      stack.update(rows);
      await tester.pump();
      while (stack.rowsHeight != rest) {
        expect(stack.rowsRoom, 36);
        expect(stack.rowsHeight, lessThanOrEqualTo(stack.rowsRoom));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(stack.rowsRoom, rest);
    }
    stack.dispose();
  });

  testWidgets('after dispose every call does nothing', (tester) async {
    open(tester, [_pinned]);
    var heard = 0;
    stack.dispose();
    expect(() {
      stack
        ..addListener(() => heard++)
        ..update([_pinned, _playing])
        ..policy = HeaderPanelPolicy.androidChat
        ..measured('playing', 20)
        ..dispose();
    }, returnsNormally);
    expect(heard, 0);
    expect(stack.slots, hasLength(1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('rule 9: the rows a screen opens with are open, with no '
      'motion', (tester) async {
    open(tester, [_playing, _pinned]);
    expect(stack.height.value, 84);
    expect(slot(_playing).top, 48);
    expect(slot(_playing).frame, HeaderPanelFrame.rest);
    expect(tester.binding.hasScheduledFrame, isFalse);
    stack.dispose();
  });

  testWidgets('rule 9: one that is measured opens at its height at once', (
    tester,
  ) async {
    open(tester, [_row(HeaderPanelKind.playing, null)]);
    expect(stack.height.value, 0);
    stack.measured('playing', 36);
    expect(heights, [36]);
    expect(slot(_playing).frame, HeaderPanelFrame.rest);
    stack.dispose();
  });

  testWidgets('rule 8: a row comes on the platform\'s clock, and the height '
      'with it', (tester) async {
    open(tester, [_pinned]);
    stack.update([_pinned, _playing]);
    await tester.pump();
    expect(stack.height.value, 48);
    for (final at in [50, 100, 150]) {
      await tester.pump(const Duration(milliseconds: 50));
      final t = Curves.easeOutQuint.transform(at / 420);
      expect(stack.height.value, closeTo(48 + 36 * t, 1e-9));
      expect(slot(_playing).top, 48, reason: 'it opens in its place');
      expect(slot(_playing).frame.opacity, closeTo(t, 1e-9));
      expect(slot(_playing).frame.scale, closeTo(0.95 + 0.05 * t, 1e-9));
      expect(slot(_playing).separator, closeTo(t, 1e-9));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(stack.height.value, 84);
    expect(tester.binding.hasScheduledFrame, isFalse);
    stack.dispose();
  });

  testWidgets('a row that goes gives its height up, and the ones under it '
      'move up with it', (tester) async {
    final location = _row(HeaderPanelKind.liveLocation, 30);
    open(tester, [_pinned, _playing, location]);
    stack.update([_pinned, location]);
    expect(stack.shows('playing'), isFalse);
    expect(slot(_playing).isLeaving, isTrue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final t = Curves.easeOutQuint.transform(100 / 420);
    expect(stack.height.value, closeTo(114 - 36 * t, 1e-9));
    expect(slot(location).top, closeTo(84 - 36 * t, 1e-9));
    expect(slot(_playing).top, 48);
    await tester.pump(const Duration(milliseconds: 400));
    expect(stack.height.value, 78);
    expect(stack.slots, hasLength(2));
    stack.dispose();
  });

  testWidgets('one height, told only when it is another one', (tester) async {
    open(tester, [_pinned]);
    stack
      ..update([_pinned])
      ..update([_row(HeaderPanelKind.pinned, 48)])
      ..measured('pinned', 48)
      ..measured('nobody', 48)
      ..policy = policy.copyWith();
    await tester.pumpAndSettle();
    expect(heights, isEmpty);

    stack.update([_pinned, _playing]);
    await tester.pumpAndSettle();
    expect(heights.last, 84);
    expect(heights.toSet(), hasLength(heights.length));
    expect(heights, [...heights]..sort());
    stack.dispose();
  });

  group('rule 6: a row in another\'s place', () {
    testWidgets('of the same height moves nothing', (tester) async {
      final call = _row(HeaderPanelKind.call, 36);
      open(tester, [_pinned, _playing]);
      stack.update([_pinned, _playing, call]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(slot(call).top, 48);
      expect(slot(_playing).top, 48);
      expect(slot(_playing).isLeaving, isTrue);
      await tester.pumpAndSettle();
      expect(heights, isEmpty);
      expect(stack.slots.map((slot) => slot.row.id), ['pinned', 'call']);

      // The call ends: what played all along is back.
      stack.update([_pinned, _playing]);
      await tester.pumpAndSettle();
      expect(heights, isEmpty);
      expect(stack.shows('playing'), isTrue);
      stack.dispose();
    });

    testWidgets('of another height goes from the one to the other, with no '
        'jump', (tester) async {
      open(tester, [_pinned, _playing]);
      stack.update([_pinned, _call, _playing]);
      await tester.pump();
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      expect(heights.first, greaterThanOrEqualTo(84));
      expect(heights, [...heights]..sort());
      expect(heights.last, 88);
      stack.dispose();
    });

    testWidgets('opens at its whole height where rows open by it; so does a '
        'whole stack that is another', (tester) async {
      open(tester, [_playing], policy.copyWith(motion: HeaderPanelMotion.iOS));
      stack.update([_call]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(slot(_call).frame.revealed, 1);
      expect(slot(_playing).frame.revealed, 1);
      expect(slot(_call).frame.opacity, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();

      stack.update([_pinned]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(slot(_pinned).frame.revealed, 1);
      await tester.pumpAndSettle();

      stack.update([_pinned, _call]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(slot(_call).frame.revealed, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      stack.dispose();
    });

    testWidgets('is one row that turns from one kind to another: nothing '
        'comes or goes', (tester) async {
      HeaderPanelRow player(HeaderPanelKind kind) => HeaderPanelRow(
        id: 'player',
        kind: kind,
        extent: 36,
        builder: (_) => const SizedBox(),
      );
      open(tester, [player(HeaderPanelKind.playing)]);
      stack.update([player(HeaderPanelKind.listening)]);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(stack.slots.single.row.kind, HeaderPanelKind.listening);
      stack.dispose();
    });
  });

  testWidgets('a change during a change goes on from where everything is', (
    tester,
  ) async {
    open(tester, [_pinned]);
    stack.update([_pinned, _playing]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final before = stack.height.value;
    final opacity = slot(_playing).frame.opacity;
    stack.update([_pinned]);
    await tester.pump();
    expect(stack.height.value, before);
    expect(slot(_playing).frame.opacity, opacity);
    await tester.pumpAndSettle();
    expect(stack.height.value, 48);
    stack.dispose();
  });

  testWidgets('a burst of shows and hides ends where the last one says', (
    tester,
  ) async {
    open(tester, [_pinned]);
    for (var i = 0; i < 25; i++) {
      stack.update([_pinned, if (i.isEven) _playing]);
      await tester.pump(const Duration(milliseconds: 16));
      expect(stack.slots.length, lessThanOrEqualTo(2));
      expect(stack.height.value, inInclusiveRange(48, 84));
    }
    await tester.pumpAndSettle();
    expect(stack.height.value, 84);
    stack.dispose();
  });

  group('a row that finishes something of its own first', () {
    final held = _row(
      HeaderPanelKind.playing,
      36,
      leaveHold: HeaderPanelMotion.leaveHold,
    );

    testWidgets('stays for its hold, then goes', (tester) async {
      open(tester, [_pinned, held]);
      stack.update([_pinned]);
      expect(slot(held).isLeaving, isTrue);
      await tester.pump(const Duration(milliseconds: 199));
      expect(heights, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(stack.height.value, 48);
      stack.dispose();
    });

    testWidgets('and stays for good when it is given again', (tester) async {
      open(tester, [_pinned, held]);
      stack.update([_pinned]);
      await tester.pump(const Duration(milliseconds: 100));
      stack.update([_pinned, held]);
      await tester.pump(const Duration(milliseconds: 500));
      expect(heights, isEmpty);
      expect(slot(held).isLeaving, isFalse);
      stack.dispose();
    });

    testWidgets('goes at once when another takes its place', (tester) async {
      open(tester, [_pinned, held]);
      stack.update([_pinned, _call]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(slot(held).frame.opacity, lessThan(1));
      await tester.pumpAndSettle();
      stack.dispose();
    });

    testWidgets('leaves no timer behind a stack that is gone', (tester) async {
      open(tester, [_pinned, held]);
      stack
        ..update([_pinned])
        ..dispose();
    });
  });

  testWidgets('a row that grows takes the room on the same clock', (
    tester,
  ) async {
    open(tester, [_row(HeaderPanelKind.pinned, null), _playing]);
    stack.measured('pinned', 48);
    expect(stack.height.value, 84);
    stack.measured('pinned', 60);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(stack.height.value, inExclusiveRange(84, 96));
    await tester.pumpAndSettle();
    expect(slot(_playing).top, 60);
    stack.dispose();
  });

  testWidgets('the room around the rows comes with the first and goes with '
      'the last', (tester) async {
    open(tester, const [], HeaderPanelPolicy.androidChat);
    expect(stack.height.value, 0);
    stack.update([_playing]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final t = Curves.easeOutQuint.transform(50 / 420);
    expect(stack.height.value, closeTo((36 + 14) * t, 1));
    expect(stack.presence, closeTo(t, 1e-9));
    await tester.pumpAndSettle();
    expect(stack.height.value, 50);
    stack.update(const []);
    await tester.pumpAndSettle();
    expect(stack.height.value, 0);
    stack.dispose();
  });

  testWidgets('with no motion asked for, or an instant speed, a change is '
      'there at once', (tester) async {
    open(tester, [_pinned]);
    stack.update([_pinned, _playing], animate: false);
    expect(heights, [84]);
    stack
      ..speed = ChromeMotionSpeed.instant
      ..update([_pinned]);
    expect(heights, [84, 48]);
    expect(tester.binding.hasScheduledFrame, isFalse);
    stack.dispose();
  });

  testWidgets('a motion of the host\'s replaces the platform\'s', (
    tester,
  ) async {
    open(
      tester,
      [_pinned],
      policy.copyWith(
        motion: HeaderPanelMotion(
          change: const MotionSpec(Duration(seconds: 1), Curves.linear),
          frameOf: (shown) => HeaderPanelFrame(opacity: shown * shown),
        ),
      ),
    );
    stack.update([_pinned, _playing]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(stack.height.value, 66);
    expect(slot(_playing).frame, const HeaderPanelFrame(opacity: 0.25));
    await tester.pumpAndSettle();
    stack.dispose();
  });
}
