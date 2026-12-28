/// The bars of a recording that runs in a bar, value by value.
library;

import 'dart:ui';

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const spec = RecordLiveWaveSpec();

  group('the bars', () {
    test('one for every step of the recording, by its own time', () {
      final bars = RecordLiveBars(spec)..start(Duration.zero);
      expect(bars.heights, isEmpty);
      bars.add(const Duration(milliseconds: 42), 0.5);
      expect(bars.heights, isEmpty, reason: 'a step is 43 ms');
      bars.add(const Duration(milliseconds: 43), 0.5);
      expect(bars.heights, hasLength(1));
      bars.add(const Duration(milliseconds: 43), 1);
      expect(bars.heights, hasLength(1), reason: 'the time stands');
      bars.add(const Duration(milliseconds: 43 * 4), 0.5);
      expect(bars.heights, hasLength(4), reason: 'three steps in one update');
    });

    test('each is as high as it is loud against the loudest so far, and '
        'keeps its height', () {
      final bars = RecordLiveBars(spec)..start(Duration.zero);
      for (final (i, level) in const [0.02, 0.5, 0.25, 1.0, 0.25].indexed) {
        bars.add(spec.every * (i + 1), level);
      }
      // The quietest that counts as the loudest is 0.05.
      expect(bars.heights, [
        closeTo(0.4, 1e-9),
        1,
        closeTo(0.5, 1e-9),
        1,
        closeTo(0.25, 1e-9),
      ]);
    });

    test('a recording taken up again goes on from its time; another starts '
        'anew', () {
      final bars = RecordLiveBars(spec)
        ..start(Duration.zero)
        ..add(spec.every * 2, 0.5);
      bars.add(spec.every * 3, 0.5);
      expect(bars.heights, hasLength(3));
      bars.start(const Duration(seconds: 60));
      expect(bars.heights, isEmpty);
      bars.add(const Duration(seconds: 60) + spec.every, 0.05);
      expect(bars.heights, [1], reason: 'the loudest is forgotten too');
    });

    test('it keeps no more than the widest bar shows', () {
      final bars = RecordLiveBars(const RecordLiveWaveSpec(most: 5))
        ..start(Duration.zero);
      for (var i = 1; i <= 9; i++) {
        bars.add(spec.every * i, i / 10);
      }
      expect(bars.heights, hasLength(5));
    });
  });

  group('where they are', () {
    test('they come in at the right and fill the room to the left', () {
      const size = Size(100, 28);
      final few = spec.barsIn(size, const [0, 0.5, 1]);
      expect([for (final bar in few) bar.left], [85, 91, 97]);
      expect([for (final bar in few) bar.width], everyElement(3));
      expect([for (final bar in few) bar.height], [3, 14, 28]);
      expect([for (final bar in few) bar.top], [12.5, 7, 0]);
      expect(few.first.tlRadius, const Radius.circular(1.5));
    });

    test('of more than fit the last stay', () {
      const size = Size(100, 28);
      expect(spec.capacityIn(100), 17);
      final all = spec.barsIn(size, [
        for (var i = 0; i < 40; i++) i == 39 ? 1 : 0,
      ]);
      expect(all, hasLength(17));
      expect(all.first.left, 1);
      expect(all.last.right, 100);
      expect(all.last.height, 28);
      expect(spec.barsIn(Size.zero, const [1]), isEmpty);
    });

    test('a host changes every measure', () {
      const own = RecordLiveWaveSpec(
        barWidth: 4,
        barGap: 1,
        barLow: 6,
        radius: 0,
      );
      final bars = own.barsIn(const Size(20, 20), const [0, 1]);
      expect([for (final bar in bars) bar.left], [11, 16]);
      expect(bars.first.height, 6);
      expect(bars.first.tlRadius, Radius.zero);
      expect(own, isNot(spec));
      expect(spec.copyWith(barWidth: 4, barGap: 1, barLow: 6, radius: 0), own);
    });
  });
}
