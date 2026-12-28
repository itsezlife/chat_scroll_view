import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';
import 'unread_reactions_support.dart';

void main() {
  late UnreadReactionsBench bench;
  setUp(() => bench = UnreadReactionsBench());

  /// The body over [bench]; everything is let go after it.
  void benchTest(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        await body(tester);
        await tester.pump(UnreadReactionsController.confirmedFor);
        bench.dispose();
        await tester.pump();
      });

  int count() => bench.controller.state.data.count;

  group('read by sight', () {
    benchTest('a row that comes into view: one read and one effect; gone and '
        'back, nothing more', (tester) async {
      bench.server.value = 1;
      final row = bench.row(7, unreadBy: {101: heart}, top: 900);
      await bench.frame(tester);
      expect(bench.host.reads, isEmpty);
      expect(count(), 1);

      row.top = 300;
      await bench.frame(tester);
      expect(bench.host.reads, [
        {7},
      ]);
      expect(count(), 0);
      expect(bench.effects, [(7, heart)]);

      row.top = 900;
      await bench.frame(tester);
      row.top = 300;
      await bench.frame(tester);
      row.leave();
      bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      expect(bench.host.reads, hasLength(1));
      expect(bench.effects, hasLength(1));
    });

    benchTest('rows of one frame are read in one call', (tester) async {
      bench.server.value = 3;
      bench
        ..row(7, unreadBy: {101: heart}, top: 300)
        ..row(8, unreadBy: {101: thumb}, top: 400)
        ..row(9, unreadBy: {101: thumb}, top: 2000);
      await bench.frame(tester);
      expect(bench.host.reads, [
        {7, 8},
      ]);
      expect(count(), 1);
    });

    benchTest('a reaction that comes while its row is in view: read at once, '
        'played 200 ms later', (tester) async {
      final row = bench.row(7, unreadBy: {}, top: 300);
      await bench.frame(tester);
      bench.server.value = 1;
      row.show({101: heart});
      await bench.frame(tester);
      expect(bench.host.reads, hasLength(1));
      expect(bench.effects, isEmpty);
      await tester.pump(const Duration(milliseconds: 199));
      expect(bench.effects, isEmpty);
      await tester.pump(const Duration(milliseconds: 2));
      expect(bench.effects, [(7, heart)]);
    });

    benchTest('another reaction on a message read before: read and played '
        'again, that one alone', (tester) async {
      bench.server.value = 1;
      final row = bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      await tester.pump(const Duration(milliseconds: 200));
      row.show({101: heart, 102: fire});
      await bench.frame(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(bench.host.reads, hasLength(2));
      expect(bench.effects, [(7, heart), (7, fire)]);
    });

    benchTest('nothing while the chat is not read or moves; then what is in '
        'view', (tester) async {
      bench.server.value = 1;
      bench.reading.value = false;
      bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      expect(bench.host.reads, isEmpty);

      bench.host.isMoving = true;
      bench.reading.value = true;
      await bench.frame(tester);
      expect(bench.host.reads, isEmpty);

      bench.host.isMoving = false;
      await bench.frame(tester);
      expect(bench.host.reads, hasLength(1));
    });

    benchTest('in a group a phone throws the pictures of who reacted with '
        'the reaction it plays', (tester) async {
      bench.server.value = 1;
      bench.row(7, unreadBy: {101: heart, 102: thumb, 103: thumb}, top: 300);
      await bench.frame(tester);
      await tester.pump(const Duration(milliseconds: 200));
      final run = bench.flight.runs.value.single;
      expect(run.reaction, thumb, reason: 'the newest');
      expect(run.people, const [UserId(102), UserId(103)]);
    });

    benchTest('a desktop plays each reaction, and throws nobody', (
      tester,
    ) async {
      bench
        ..desktop()
        ..server.value = 1
        ..row(7, unreadBy: {101: heart, 102: thumb}, top: 300);
      await bench.frame(tester);
      expect(bench.effects, unorderedEquals([(7, heart), (7, thumb)]));
      expect(bench.flight.runs.value.expand((run) => run.people), isEmpty);
    });

    benchTest('a read of an earlier run still on its way: neither sent nor '
        'played again', (tester) async {
      bench.host.pending = (messages: {7}, all: false);
      bench.server.value = 2;
      bench.controller.restored();
      expect(count(), 1);
      bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(bench.host.reads, isEmpty);
      expect(bench.effects, isEmpty);
    });
  });

  group('what is seen', () {
    const clip = Rect.fromLTRB(0, 100, 400, 700);
    Rect row(double top) => Rect.fromLTWH(0, top, 200, 30);

    for (final (policy, top, seen) in const [
      (UnreadReactionsPolicy.mobile(), 100.0, false),
      (UnreadReactionsPolicy.mobile(), 101.0, true),
      (UnreadReactionsPolicy.mobile(), 685.0, true),
      (UnreadReactionsPolicy.mobile(), 686.0, false),
      (UnreadReactionsPolicy.desktop(), 99.0, false),
      (UnreadReactionsPolicy.desktop(), 100.0, true),
      (UnreadReactionsPolicy.desktop(), 699.0, true),
      (UnreadReactionsPolicy.desktop(), 700.0, false),
    ]) {
      test('${policy.runtimeType}, a row of 30 at $top: $seen', () {
        expect(policy.sees(row(top), clip), seen);
      });
    }
  });

  group('the count', () {
    benchTest('never below 0, and the server\'s once it knows the read', (
      tester,
    ) async {
      // The message came before the count did.
      bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      expect(count(), 0);
      bench.server.value = 1;
      expect(count(), 0, reason: 'read here already');
      bench.server.value = 0;
      bench.server.value = 2;
      expect(count(), 2);
    });

    benchTest('a read stays off until the server told it and counted, its '
        'answer before or after', (tester) async {
      bench.server.value = 3;
      bench
        ..row(7, unreadBy: {101: heart}, top: 300)
        ..row(8, unreadBy: {101: heart}, top: 400);
      await bench.frame(tester);
      expect(count(), 1);
      // The first read's, its answer still on its way.
      bench.host.tell(7, {});
      expect(count(), 1);
      bench.server.value = 2;
      await tester.pump();
      expect(count(), 1);
      bench.host.pending = UnreadReactionsBench.nothing;
      bench.controller.settled();
      expect(count(), 1);
      // The count first, both before the next frame.
      bench.server.value = 1;
      bench.host.tell(8, {});
      await tester.pump();
      expect(count(), 1);
    });

    benchTest('a read told with a newer reaction on its message: the count '
        'has that one', (tester) async {
      bench.server.value = 2;
      final row = bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      row.top = 2000;
      bench.host.tell(7, {102: fire});
      bench.server.value = 3;
      await tester.pump();
      expect(count(), 3);
    });

    benchTest('another message losing its reaction takes no read of this one '
        'off', (tester) async {
      bench.server.value = 2;
      bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      expect(count(), 1);
      // Message 8 lost its one reaction; the read of 7 is on its way.
      bench.server.value = 1;
      await tester.pump();
      expect(count(), 0);
    });

    benchTest('a read the count never answers is let go after the server '
        'took it', (tester) async {
      bench.server.value = 1;
      bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      expect(count(), 0);
      bench.host.pending = UnreadReactionsBench.nothing;
      bench.controller.settled();
      expect(count(), 0);
      await tester.pump(UnreadReactionsController.confirmedFor);
      expect(count(), 1);
    });
  });

  group('a later read', () {
    benchTest('is not let go by the time of an earlier one', (tester) async {
      bench.server.value = 3;
      bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      bench.host.pending = UnreadReactionsBench.nothing;
      bench.controller.settled();
      bench.server.value = 2;
      await tester.pump(const Duration(milliseconds: 2900));

      bench.controller.readAll();
      bench.host.pending = UnreadReactionsBench.nothing;
      bench.controller.settled();
      await tester.pump(const Duration(milliseconds: 200));
      expect(count(), 0);
      await tester.pump(UnreadReactionsController.confirmedFor);
      expect(count(), 2);
    });
  });

  group('the way to the next', () {
    benchTest('goes to the oldest; a burst asks and goes once', (tester) async {
      bench.server.value = 2;
      bench.source.unread[bench.chat] = {20, 9};
      final arrived = bench.host.going = Completer<void>();
      for (var i = 0; i < 5; i++) {
        unawaited(bench.controller.next());
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(bench.source.requests, hasLength(1));
      expect(bench.host.gone, [9]);
      expect(bench.controller.state.isProcessing, isTrue);

      arrived.complete();
      await tester.pump();
      expect(bench.controller.state.isIdle, isTrue);
      unawaited(bench.controller.next());
      await tester.pump();
      expect(bench.host.gone, [9, 9]);
    });

    benchTest('a message taller than the chat, its chips under the bottom '
        'edge: scrolled on until they show', (tester) async {
      bench.server.value = 1;
      bench.source.unread[bench.chat] = {9};
      bench.row(9, unreadBy: {101: heart}, top: 1200);
      unawaited(bench.controller.next());
      await tester.pump();
      // The row's bottom is at 1230, the chat's edge at 700.
      expect(bench.host.down, [530 + UnreadReactionsController.margin]);
    });

    benchTest('the chips in view already: no scroll more', (tester) async {
      bench.server.value = 1;
      bench.source.unread[bench.chat] = {9};
      bench.row(9, unreadBy: {101: heart}, top: 300);
      unawaited(bench.controller.next());
      await tester.pump();
      expect(bench.host.gone, [9]);
      expect(bench.host.down, isEmpty);
    });

    benchTest('none left on the server: read all, the count was behind', (
      tester,
    ) async {
      bench.server.value = 1;
      unawaited(bench.controller.next());
      await tester.pump();
      expect(bench.host.gone, isEmpty);
      expect(bench.host.allReads, 1);
      expect(count(), 0);
    });

    benchTest('the server not reached: failed, the count stays, a press asks '
        'again', (tester) async {
      bench.server.value = 1;
      bench.source.unreachable = true;
      unawaited(bench.controller.next());
      await tester.pump();
      expect(bench.controller.state.isFailed, isTrue);
      expect(count(), 1);

      bench.source
        ..unreachable = false
        ..unread[bench.chat] = {4};
      unawaited(bench.controller.next());
      await tester.pump();
      expect(bench.host.gone, [4]);
    });

    benchTest('a read on its way is waited for before the server is asked', (
      tester,
    ) async {
      bench.server.value = 2;
      bench.source.unread[bench.chat] = {7, 20};
      bench.row(7, unreadBy: {101: heart}, top: 300);
      await bench.frame(tester);
      unawaited(bench.controller.next());
      await tester.pump(const Duration(milliseconds: 100));
      expect(bench.source.requests, isEmpty);

      bench.source.unread[bench.chat] = {20};
      bench.host.pending = UnreadReactionsBench.nothing;
      bench.controller.settled();
      await tester.pump();
      expect(bench.host.gone, [20]);
    });
  });

  benchTest('a reaction that comes while read all is on its way: read and '
      'played, the count ends at 0', (tester) async {
    bench.server.value = 4;
    final row = bench.row(7, unreadBy: {}, top: 300);
    await bench.frame(tester);
    bench.controller.readAll();
    // The server took the call, then a peer reacted; its answer is late.
    row.show({102: fire});
    bench.server.value = 1;
    await bench.frame(tester);
    expect(bench.host.reads, [
      {7},
    ]);
    await tester.pump(const Duration(milliseconds: 201));
    expect(bench.effects, [(7, fire)]);

    bench.host.pending = (messages: {7}, all: false);
    bench.controller.settled();
    expect(count(), 0);
    await tester.pump(UnreadReactionsController.confirmedFor);
    expect(count(), 0, reason: 'its read is on its way');
  });

  benchTest('read all: sent once, 0 at once, and a row in view plays '
      'nothing', (tester) async {
    bench.server.value = 4;
    final row = bench.row(7, unreadBy: {101: heart}, top: 2000);
    await bench.frame(tester);
    bench.controller
      ..readAll()
      ..readAll();
    expect(bench.host.allReads, 1);
    expect(count(), 0);
    row.top = 300;
    await bench.frame(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(bench.effects, isEmpty);
    expect(bench.host.reads, isEmpty);

    bench.host.pending = UnreadReactionsBench.nothing;
    bench.server.value = 0;
    bench.server.value = 1;
    expect(count(), 1, reason: 'a new one after it');
  });
}
