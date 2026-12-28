/// When what is counted down goes, as those who show it hear it.
///
/// **Seam:** `MediaDeadlines` over a clock of its own.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026);
  DateTime after(int seconds) => start.add(Duration(seconds: seconds));

  test('an end that was asked about is told as it comes, each once', () {
    fakeAsync((async) {
      final deadlines = MediaDeadlines(now: () => start.add(async.elapsed));
      final told = <int>[];
      deadlines.addListener(() => told.add(async.elapsed.inMilliseconds));

      expect(deadlines.isPast(after(3)), isFalse);
      expect(deadlines.isPast(after(3)), isFalse);
      expect(deadlines.isPast(after(10)), isFalse);
      expect(deadlines.isPast(start), isTrue);
      async.elapse(const Duration(seconds: 9));
      expect(told, [3000]);
      expect(deadlines.isPast(after(3)), isTrue);
      async.elapse(const Duration(minutes: 1));
      expect(told, [3000, 10000]);
      expect(async.pendingTimers, isEmpty);
      deadlines.dispose();
    });
  });

  test('an end that passed while the device slept is told as it wakes', () {
    fakeAsync((async) {
      var slept = Duration.zero;
      final deadlines = MediaDeadlines(
        now: () => start.add(async.elapsed + slept),
      );
      var told = 0;
      deadlines
        ..addListener(() => told++)
        ..isPast(after(30));
      async.elapse(const Duration(seconds: 2));
      slept = const Duration(minutes: 5);
      async.elapse(const Duration(seconds: 1));
      expect(told, 1);
      deadlines.dispose();
    });
  });

  test('nothing is told, and no timer runs, after dispose', () {
    fakeAsync((async) {
      final deadlines = MediaDeadlines(now: () => start.add(async.elapsed));
      expect(deadlines.isPast(after(3)), isFalse);
      deadlines.dispose();
      expect(async.pendingTimers, isEmpty);
      expect(deadlines.isPast(after(9)), isFalse);
      expect(async.pendingTimers, isEmpty);
    });
  });
}
