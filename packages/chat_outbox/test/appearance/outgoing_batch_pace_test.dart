/// How the messages of one pick (an album each) go in: one after another,
/// each once its own work is done, or all together once every one's is.
///
/// **Seam:** `OutgoingBatchPace.run` over completers standing in for each
/// message's own work (its previews read); observed through the order and
/// the moment each send is made.
library;

import 'dart:async';

import 'package:chat_outbox/chat_outbox.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('each', () {
    test('a message goes in once its own work is done and the one before it '
        'is in, in order', () async {
      final work = {
        for (final send in ['a', 'b', 'c']) send: Completer<void>(),
      };
      final asked = <String>[];
      final sent = <String>[];
      final run = OutgoingBatchPace.each.run(
        work.keys.toList(),
        ready: (send) {
          asked.add(send);
          return work[send]!.future;
        },
        send: sent.add,
      );

      await pumpEventQueue();
      expect(asked, ['a'], reason: 'one message at a time');
      expect(sent, isEmpty);

      work['a']!.complete();
      await pumpEventQueue();
      expect(sent, ['a']);
      expect(asked, ['a', 'b'], reason: 'the next starts once one is in');

      work['b']!.complete();
      await pumpEventQueue();
      expect(sent, ['a', 'b']);

      work['c']!.complete();
      await run;
      expect(sent, ['a', 'b', 'c']);
    });

    test('a send that throws ends the run with its error', () async {
      final sent = <String>[];
      await expectLater(
        OutgoingBatchPace.each.run(
          ['a', 'b'],
          ready: (_) async {},
          send: (send) {
            if (send == 'a') throw StateError('refused');
            sent.add(send);
          },
        ),
        throwsStateError,
      );
      expect(sent, isEmpty);
    });
  });

  group('together', () {
    test('every message goes in at once, in order, once all of their work '
        'is done', () async {
      final work = {
        for (final send in ['a', 'b', 'c']) send: Completer<void>(),
      };
      final asked = <String>[];
      final sent = <String>[];
      final run = OutgoingBatchPace.together.run(
        work.keys.toList(),
        ready: (send) {
          asked.add(send);
          return work[send]!.future;
        },
        send: sent.add,
      );

      await pumpEventQueue();
      expect(asked, ['a', 'b', 'c'], reason: 'all start at once');

      work['c']!.complete();
      work['a']!.complete();
      await pumpEventQueue();
      expect(sent, isEmpty, reason: 'b is not ready');

      work['b']!.complete();
      await run;
      expect(sent, ['a', 'b', 'c']);
    });
  });

  test('the presets: Android and the desktop one after another, iOS '
      'together', () {
    expect(
      const OutgoingAppearancePolicy.android().batchPace,
      OutgoingBatchPace.each,
    );
    expect(
      const OutgoingAppearancePolicy.desktop().batchPace,
      OutgoingBatchPace.each,
    );
    expect(
      const OutgoingAppearancePolicy.ios().batchPace,
      OutgoingBatchPace.together,
    );
    expect(
      OutgoingAppearancePolicy.web(compactTouch: true).batchPace,
      OutgoingBatchPace.each,
    );
  });
}
