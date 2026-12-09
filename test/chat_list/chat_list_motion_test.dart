import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String itemOf(Object key) => 'item $key';

  test('a row moved to the top slides from where it was', () {
    final motion = ChatListMotion<String>(keys: ['a', 'b', 'c']);
    final moves = motion.change(['c', 'a', 'b'], 1, itemOf: itemOf);
    expect(moves, isTrue);
    // c was in slot 2: drawn 2 rows down at the start, home at the end.
    expect(motion.offsetOf('c', 0), 2);
    expect(motion.offsetOf('c', 0.5), 1);
    expect(motion.offsetOf('c', 1), 0);
    // a and b shift down one row.
    expect(motion.offsetOf('a', 0), -1);
    expect(motion.opacityOf('c', 0), 1);
  });

  test('the same order moves nothing', () {
    final motion = ChatListMotion<String>(keys: ['a', 'b']);
    expect(motion.change(['a', 'b'], 1, itemOf: itemOf), isFalse);
    expect(motion.moving, isFalse);
  });

  test('a change mid-motion starts from where each row is drawn', () {
    final motion = ChatListMotion<String>(keys: ['a', 'b', 'c'])
      ..change(['c', 'a', 'b'], 1, itemOf: itemOf);
    // Halfway, c is drawn at slot 1; it moves back to slot 2.
    motion.change(['a', 'b', 'c'], 0.5, itemOf: itemOf);
    expect(motion.slotOf('c', 0), 1);
    expect(motion.slotOf('c', 1), 2);
  });

  test('one or two inserts appear at once, more fade in', () {
    final few = ChatListMotion<String>(keys: ['a'])
      ..change(['x', 'a'], 1, itemOf: itemOf);
    expect(few.opacityOf('x', 0), 1);
    expect(few.offsetOf('a', 0), -1);

    final many = ChatListMotion<String>(keys: ['a'])
      ..change(['x', 'y', 'z', 'a'], 1, itemOf: itemOf);
    expect(many.opacityOf('x', 0), 0);
    expect(many.opacityOf('x', 1), 1);
  });

  test('a removed row stays as a ghost in its slot until settled', () {
    final motion = ChatListMotion<String>(keys: ['a', 'b', 'c'])
      ..change(['a', 'c'], 1, itemOf: itemOf);
    expect(motion.ghosts.single.key, 'b');
    expect(motion.ghosts.single.item, 'item b');
    expect(motion.ghostsAt(1).single.key, 'b');
    expect(motion.offsetOf('c', 0), 1);
    motion.settle();
    expect(motion.ghosts, isEmpty);
    expect(motion.moving, isFalse);
  });

  test('a ghost past the end keeps a slot for itself', () {
    final motion = ChatListMotion<String>(keys: ['a', 'b'])
      ..change(['a'], 1, itemOf: itemOf);
    expect(motion.slotsFor(1), 2);
  });

  test('reset takes the order with no motion', () {
    final motion = ChatListMotion<String>(keys: ['a', 'b'])
      ..change(['b', 'a'], 1, itemOf: itemOf)
      ..reset(['x']);
    expect(motion.moving, isFalse);
    expect(motion.offsetOf('x', 0), 0);
  });

  group('open guard', () {
    testWidgets('a held open ignores taps until it completes', (tester) async {
      final guard = ChatListOpenGuard();
      final running = Completer<void>();
      var opens = 0;
      Future<void> open() {
        opens++;
        return running.future;
      }

      expect(guard.run(open), isTrue);
      expect(guard.run(open), isFalse);
      expect(guard.busy, isTrue);
      running.complete();
      await tester.pump();
      expect(guard.busy, isFalse);
      expect(guard.run(() {}), isTrue);
      expect(opens, 1);
      await tester.pump();
    });

    testWidgets('an open that answers at once frees the guard next frame', (
      tester,
    ) async {
      final guard = ChatListOpenGuard();
      var opens = 0;
      void open() => opens++;
      guard
        ..run(open)
        ..run(open)
        ..run(open);
      expect(opens, 1);
      await tester.pump();
      expect(guard.busy, isFalse);
    });
  });
}
