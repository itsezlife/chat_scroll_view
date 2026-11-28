import 'package:chat_outbox/src/ids/outgoing_id_strategy.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_outbox/src/testing/fake_outgoing_tail.dart';
import 'package:flutter_test/flutter_test.dart';

/// The behaviour every [OutgoingIdStrategy] must have, as a test suite to
/// run against an implementation.
abstract final class OutgoingIdStrategyContract {
  /// Runs the contract against the strategies [create] returns over a fresh
  /// [FakeOutgoingTail] whose newest confirmed message is 100.
  ///
  /// [appendsIncoming] is for a strategy that appends incoming messages at
  /// the end instead of placing them before the tail: its `incoming` takes
  /// nothing and the rows above stop being moved.
  ///
  /// [holdsFailed] is for a strategy whose ids are the host's own
  /// (`LocalIds`): a failed row is held where it is for good, with every row
  /// above it, a row is confirmed where it sits, and a held row's retry is a
  /// new row at the end. Without it a failed row moves nothing and a row is
  /// confirmed at `tip+1` (`SequentialServerIds`).
  static void run(
    OutgoingIdStrategy Function(FakeOutgoingTail tail) create, {
    bool appendsIncoming = false,
    bool holdsFailed = false,
  }) {
    group('OutgoingIdStrategy contract', () {
      late FakeOutgoingTail tail;
      late OutgoingIdStrategy strategy;

      setUp(() {
        tail = FakeOutgoingTail();
        strategy = create(tail);
      });

      int allocate(String id, {bool restored = false, int? at}) =>
          strategy.allocate(
            ClientMessageId(id),
            (position) => FakeTailMessage(position, id),
            restored: restored,
            at: at,
          );

      int? retry(String id) => strategy.retry(
        ClientMessageId(id),
        (position) => FakeTailMessage(position, id),
      );

      /// Confirms [id] as the host does: the confirmed message replaces the
      /// row at the position the strategy answers.
      int? confirm(String id) {
        final at = strategy.confirm(ClientMessageId(id));
        if (at != null) tail.update(FakeTailMessage(at));
        return at;
      }

      /// The strategy's view and the rows agree.
      void expectTail(List<String> order) {
        expect(strategy.tail, order, reason: 'the strategy order');
        expect(tail.provisional, order, reason: 'the rows');
        for (final (index, id) in order.indexed) {
          expect(
            strategy.positionOf(ClientMessageId(id)),
            strategy.tip + 1 + index,
          );
        }
      }

      group('allocate', () {
        test('rows take tip+1 … tip+k in creation order', () {
          expect(allocate('a'), 101);
          expect(allocate('b'), 102);
          expect(allocate('c'), 103);

          expect(strategy.tip, 100);
          expectTail(['a', 'b', 'c']);
          expect(tail.rebases, isEmpty);
        });

        test('the first row follows the newest message', () {
          tail.insertMessage(FakeTailMessage(101));

          expect(allocate('a'), 102);
          expect(strategy.tip, 101);
        });

        test('a new row goes after every row already in the tail, a row '
            'of a failed message among them, in one insert', () {
          allocate('a');
          allocate('b');

          expect(allocate('c'), 103);

          expectTail(['a', 'b', 'c']);
          expect(tail.rebases, isEmpty);
        });

        test('after a restart the rows take positions in the order placed', () {
          allocate('s1', restored: true);
          allocate('f1', restored: true);
          allocate('s2', restored: true);

          expectTail(['s1', 'f1', 's2']);
          expect(tail.rebases, isEmpty);
        });

        test('answers no position for a row it never placed', () {
          expect(strategy.positionOf(const ClientMessageId('nope')), isNull);
        });
      });

      group('retry', () {
        test('a retried row moves to the end of the tail in one move', () {
          allocate('a');
          allocate('b');
          allocate('c');

          retry('a');

          expectTail(['b', 'c', 'a']);
          expect(tail.rebases, hasLength(1));
        });

        test('the last row retried does not move', () {
          allocate('a');
          allocate('b');

          retry('b');

          expectTail(['a', 'b']);
          expect(tail.rebases, isEmpty);
        });

        test('a retried row that is retried again moves to the end again', () {
          allocate('a');
          allocate('b');
          allocate('c');
          retry('a');

          retry('b');

          expectTail(['c', 'a', 'b']);
        });
      });

      group('remove', () {
        test('a removed row leaves and the rows after it move down', () {
          allocate('a');
          allocate('b');
          allocate('c');

          expect(strategy.remove(const ClientMessageId('b')), isTrue);

          expectTail(['a', 'c']);
          expect(strategy.positionOf(const ClientMessageId('b')), isNull);
          expect(tail.at(103), isNull);
        });

        test('the next row may take a removed row\'s position', () {
          allocate('a');
          allocate('b');
          strategy.remove(const ClientMessageId('b'));

          expect(allocate('c'), 102);
        });

        test('the last row removed empties the tail', () {
          allocate('a');

          strategy.remove(const ClientMessageId('a'));

          expectTail([]);
          expect(strategy.tip, 100);
          expect(allocate('b'), 101);
        });

        test('answers false for a row it does not hold', () {
          expect(strategy.remove(const ClientMessageId('nope')), isFalse);
          expect(tail.rebases, isEmpty);
        });
      });

      group('removeAll', () {
        test('the rows leave together in one rebaseTail and the rows after '
            'them move down', () {
          allocate('a');
          allocate('b');
          allocate('c');
          allocate('d');

          expect(
            strategy.removeAll([
              const ClientMessageId('b'),
              const ClientMessageId('d'),
              const ClientMessageId('nope'),
            ]),
            {'b', 'd'},
          );

          expectTail(['a', 'c']);
          expect(tail.rebases, hasLength(1));
          expect(strategy.positionOf(const ClientMessageId('b')), isNull);
          expect(strategy.positionOf(const ClientMessageId('d')), isNull);
          expect(tail.at(103), isNull);
          expect(tail.at(104), isNull);
        });

        test('every row removed empties the tail', () {
          allocate('a');
          allocate('b');

          expect(
            strategy.removeAll([
              const ClientMessageId('a'),
              const ClientMessageId('b'),
            ]),
            {'a', 'b'},
          );

          expectTail([]);
          expect(allocate('c'), 101);
        });

        test('answers none and moves nothing for rows it does not hold', () {
          allocate('a');

          expect(strategy.removeAll([const ClientMessageId('nope')]), isEmpty);
          expect(strategy.removeAll([]), isEmpty);
          expect(tail.rebases, isEmpty);
        });
      });

      group('confirm', () {
        test('the confirmed row leaves at tip+1 and the tip advances', () {
          allocate('a');
          allocate('b');

          expect(strategy.confirm(const ClientMessageId('a')), 101);
          tail.update(FakeTailMessage(101));

          expect(strategy.tip, 101);
          expectTail(['b']);
          expect(strategy.positionOf(const ClientMessageId('a')), isNull);
        });

        if (holdsFailed) {
          test('a row is confirmed where it sits; the rows above it are held '
              'there, and nothing moves', () {
            allocate('a');
            allocate('b');
            allocate('c');

            expect(confirm('b'), 102);

            expect(tail.rebases, isEmpty);
            expect(strategy.held, {'a': 101});
            expect(tail.held, {101});
            expectTail(['c']);
            expect(strategy.positionOf(const ClientMessageId('c')), 103);
          });
        } else {
          test('a row not at tip+1 moves there first: the rows above it, '
              'still waiting, pass below it in one move', () {
            allocate('a');
            allocate('b');
            allocate('c');

            expect(strategy.confirm(const ClientMessageId('c')), 101);
            tail.update(FakeTailMessage(101));

            expectTail(['a', 'b']);
            expect(tail.rebases, hasLength(1));
            expect(strategy.positionOf(const ClientMessageId('a')), 102);
          });
        }

        test('the only row confirmed leaves the tail empty', () {
          allocate('a');

          expect(strategy.confirm(const ClientMessageId('a')), 101);
          tail.update(FakeTailMessage(101));

          expectTail([]);
          expect(strategy.tip, 101);
          expect(allocate('b'), 102);
        });

        test('answers null for a row it does not hold', () {
          expect(strategy.confirm(const ClientMessageId('nope')), isNull);
        });
      });

      group('fail', () {
        if (holdsFailed) {
          test('a failed row is held where it is, with every row above it; '
              'later rows and incoming messages go below it', () {
            allocate('a');
            allocate('b');
            allocate('c');

            strategy.fail(const ClientMessageId('b'));

            expect(strategy.held, {'a': 101, 'b': 102});
            expect(tail.held, {101, 102});
            expectTail(['c']);
            if (!appendsIncoming) {
              expect(strategy.incoming([FakeTailMessage(103)]), isTrue);
              expect(tail.identityAt(103), 'confirmed');
              expectTail(['c']);
              expect(strategy.positionOf(const ClientMessageId('c')), 104);
            }
            final next = allocate('d');
            expect(tail.identityAt(next), 'd');
            expect(strategy.positionOf(const ClientMessageId('b')), 102);
            expect(tail.identityAt(102), 'b');
          });

          test('a held row stays at its position across several later '
              'confirmed sends', () {
            allocate('f');
            strategy.fail(const ClientMessageId('f'));

            for (final id in ['n1', 'n2', 'n3']) {
              final at = allocate(id);
              expect(confirm(id), at);
            }

            expect(strategy.positionOf(const ClientMessageId('f')), 101);
            expect(tail.identityAt(101), 'f');
            expect(
              [for (var id = 102; id <= 104; id++) tail.identityAt(id)],
              ['confirmed', 'confirmed', 'confirmed'],
            );
            expect(tail.rebases, isEmpty);
          });

          test('a held row retried is removed, its id left a hole, and comes '
              'back as a new row at the end', () {
            allocate('f');
            strategy.fail(const ClientMessageId('f'));
            allocate('n');
            confirm('n');

            expect(retry('f'), 103);

            expect(tail.removed, [101]);
            expect(tail.at(101), isNull);
            expect(tail.identityAt(102), 'confirmed');
            expect(strategy.held, isEmpty);
            expect(tail.held, isEmpty);
            expectTail(['f']);
          });

          test('a held row deleted is removed and nothing shifts', () {
            allocate('f');
            strategy.fail(const ClientMessageId('f'));
            allocate('n');
            confirm('n');
            allocate('m');

            expect(strategy.remove(const ClientMessageId('f')), isTrue);

            expect(tail.removed, [101]);
            expect(tail.identityAt(102), 'confirmed');
            expect(strategy.positionOf(const ClientMessageId('m')), 103);
            expect(strategy.positionOf(const ClientMessageId('f')), isNull);
          });

          test('held and moving rows leave together', () {
            allocate('f');
            strategy.fail(const ClientMessageId('f'));
            allocate('m');

            expect(
              strategy.removeAll([
                const ClientMessageId('f'),
                const ClientMessageId('m'),
              ]),
              {'f', 'm'},
            );

            expect(tail.removed, [101]);
            expectTail([]);
            expect(strategy.held, isEmpty);
          });

          test('a held row confirmed is confirmed in place and released', () {
            allocate('f');
            strategy.fail(const ClientMessageId('f'));
            allocate('m');

            expect(confirm('f'), 101);

            expect(strategy.held, isEmpty);
            expect(tail.held, isEmpty);
            expect(tail.identityAt(101), 'confirmed');
            expectTail(['m']);
          });

          test('a restored row goes back at the position it was held at, '
              'held, when that slot is free', () {
            expect(allocate('f', restored: true, at: 99), 99);

            expect(tail.identityAt(99), 'f');
            expect(strategy.held, {'f': 99});
            expect(tail.held, {99});
            expect(allocate('n'), 101);
          });

          test('a restored row whose slot is taken goes to the end', () {
            expect(allocate('f', restored: true, at: 100), 101);

            expect(strategy.held, isEmpty);
            expectTail(['f']);
          });
        } else {
          test('a failed row moves nothing and holds nothing', () {
            allocate('a');
            allocate('b');

            strategy.fail(const ClientMessageId('a'));

            expectTail(['a', 'b']);
            expect(strategy.held, isEmpty);
            expect(tail.held, isEmpty);
            expect(tail.rebases, isEmpty);
          });

          test(
            'a position to restore at is ignored: the row goes to the end',
            () {
              expect(allocate('f', restored: true, at: 99), 101);
              expectTail(['f']);
            },
          );
        }
      });

      group('allocate after the rows moved without it', () {
        test('a new row goes at the next free id even when the rows the '
            'strategy knows were moved past it (a fetch), so an allocation '
            'never asks for a reorder', () {
          allocate('f');
          strategy.fail(const ClientMessageId('f'));
          // A fetch puts server rows before the tail.
          if (tail.provisional.isNotEmpty) {
            tail.rebaseTail(
              order: [for (final id in tail.provisional) id],
              insert: [FakeTailMessage(101), FakeTailMessage(102)],
            );
          }
          final rebases = tail.rebases.length;

          final at = allocate('n');

          expect(tail.identityAt(at), 'n');
          expect(at, tail.newest);
          expect(tail.rebases.length, rebases);
        });
      });

      group('rows placed without the strategy', () {
        test('rows the data source put before the tail (a range fetch) move '
            'the strategy\'s positions and tip with it', () {
          allocate('a');
          allocate('b');

          // The data source applies a fetch inside the tail as this move.
          tail.rebaseTail(order: ['a', 'b'], insert: [FakeTailMessage(101)]);
          // A getter reads the strategy as it is: sync brings it to the rows.
          expect(strategy.tip, 100);
          strategy.sync();

          expect(strategy.tip, 101);
          expectTail(['a', 'b']);
          expect(allocate('c'), 104);
          expectTail(['a', 'b', 'c']);
        });
      });

      group('incoming', () {
        test('with no tail it takes nothing', () {
          expect(strategy.incoming([FakeTailMessage(101)]), isFalse);
          expect(tail.rebases, isEmpty);
        });

        if (appendsIncoming) {
          test('an incoming message is left to the host to append', () {
            allocate('a');
            allocate('b');

            expect(strategy.incoming([FakeTailMessage(103)]), isFalse);

            expect(tail.rebases, isEmpty);
            expect(strategy.tail, isEmpty);
            expect(strategy.positionOf(const ClientMessageId('a')), 101);
            expect(strategy.positionOf(const ClientMessageId('b')), 102);
          });
        } else {
          test('an incoming message at tip+1 shifts the tail by one', () {
            allocate('a');
            allocate('b');

            expect(strategy.incoming([FakeTailMessage(101)]), isTrue);

            expect(tail.identityAt(101), 'confirmed');
            expect(strategy.tip, 101);
            expectTail(['a', 'b']);
            expect(tail.rebases.single.inserted, [101]);
          });

          test('several incoming messages land above every row, which keep '
              'their order', () {
            allocate('a');
            allocate('b');

            strategy.incoming([FakeTailMessage(102), FakeTailMessage(101)]);

            expect(strategy.tip, 102);
            expectTail(['a', 'b']);
          });
        }
      });
    });
  }
}
