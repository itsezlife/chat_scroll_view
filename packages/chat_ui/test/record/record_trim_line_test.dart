/// The arithmetic of the trim line.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  const spec = RecordTrimSpec();
  // 200 between the insets for ten seconds: 20 a second.
  RecordTrimLine line([RecordTrim? trim, int seconds = 10]) => RecordTrimLine(
    width: 224,
    duration: Duration(seconds: seconds),
    spec: spec,
    rules: RecordTrimRules.android,
    trim: trim,
  );
  const s = Duration.new;

  test('the handles are at the ends of the kept part', () {
    expect(line().placeOf(RecordTrimHandle.start), 12);
    expect(line().placeOf(RecordTrimHandle.end), 212);
    final cut = line(RecordTrim(s(seconds: 2), s(seconds: 5)));
    expect(cut.placeOf(RecordTrimHandle.start), 52);
    expect(cut.placeOf(RecordTrimHandle.end), 112);
  });

  for (final (x, handle) in <(double, RecordTrimHandle?)>[
    (0, RecordTrimHandle.start),
    (36, RecordTrimHandle.start),
    (37, null),
    (187, null),
    (188, RecordTrimHandle.end),
    (224, RecordTrimHandle.end),
  ]) {
    test('a finger at $x takes ${handle?.name}', () {
      expect(line().handleAt(x), handle);
    });
  }

  test('of two handles close together the nearer one is taken', () {
    final cut = line(RecordTrim(s(seconds: 5), s(seconds: 6)));
    expect(cut.handleAt(118), RecordTrimHandle.start);
    expect(cut.handleAt(126), RecordTrimHandle.end);
  });

  test('never less than the shortest part is kept', () {
    final cut = line(RecordTrim(s(seconds: 2), s(seconds: 5)));
    expect(
      cut.moved(RecordTrimHandle.start, s(seconds: 9)),
      RecordTrim(s(seconds: 4), s(seconds: 5)),
    );
    expect(
      cut.moved(RecordTrimHandle.end, Duration.zero),
      RecordTrim(s(seconds: 2), s(seconds: 3)),
    );
  });

  test('all of it is no cut at all', () {
    final cut = line(RecordTrim(s(seconds: 2), s(seconds: 10)));
    expect(cut.moved(RecordTrimHandle.start, Duration.zero), isNull);
  });

  test('a take as short as the shortest part is not cut', () {
    final short = line(null, 1);
    expect(short.canTrim, isFalse);
    expect(short.handleAt(12), isNull);
    expect(short.moved(RecordTrimHandle.start, s(seconds: 1)), isNull);
  });

  test('a place and its time are each other\'s', () {
    expect(line().timeAt(52), s(seconds: 2));
    expect(line().timeAt(-50), Duration.zero);
    expect(line().timeAt(500), s(seconds: 10));
  });

  group('where the handles keep a width between them', () {
    // 200 between the insets for twenty seconds: ten a second.
    RecordTrimLine wide({RecordTrim? trim, RecordTrimRules? rules}) =>
        RecordTrimLine(
          width: 224,
          duration: const Duration(seconds: 20),
          spec: spec.copyWith(followsWidth: true),
          rules: rules ?? RecordTrimRules.android,
          trim: trim,
        );

    test('they come no nearer than it', () {
      expect(
        wide().moved(RecordTrimHandle.end, Duration.zero),
        const RecordTrim(Duration.zero, Duration(seconds: 4)),
      );
      expect(
        wide().moved(RecordTrimHandle.start, s(seconds: 20)),
        RecordTrim(s(seconds: 16), s(seconds: 20)),
      );
    });

    test('and no nearer than what stands between them', () {
      final line = RecordTrimLine(
        width: 224,
        duration: s(seconds: 20),
        spec: spec.copyWith(followsWidth: true, centre: 60),
        rules: RecordTrimRules.android,
      );
      expect(
        line.moved(RecordTrimHandle.end, Duration.zero),
        RecordTrim(Duration.zero, s(seconds: 6)),
      );
    });
  });

  test('without rules, and under their least length, nothing is cut', () {
    RecordTrimLine of(RecordTrimRules? rules) => RecordTrimLine(
      width: 224,
      duration: const Duration(milliseconds: 1900),
      spec: spec,
      rules: rules,
    );
    expect(of(null).canTrim, isFalse);
    expect(of(null).handleAt(12), isNull);
    expect(of(RecordTrimRules.ios).canTrim, isFalse);
    expect(of(RecordTrimRules.android).canTrim, isTrue);
  });

  test('a handle drawn beside its place is taken where it is drawn', () {
    final beside = RecordTrimLine(
      width: 224,
      duration: s(seconds: 10),
      spec: spec.copyWith(handleShift: 9, grab: 22, grabsHandle: true),
      rules: RecordTrimRules.android,
      trim: RecordTrim(s(seconds: 2), s(seconds: 5)),
    );
    // Places 52 and 112, drawn at 43 and 121.
    expect(beside.centreOf(RecordTrimHandle.start), 43);
    expect(beside.centreOf(RecordTrimHandle.end), 121);
    expect(beside.handleAt(21), RecordTrimHandle.start);
    expect(beside.handleAt(20), isNull);
    expect(beside.handleAt(66), isNull);
    expect(beside.handleAt(99), RecordTrimHandle.end);
  });
}
