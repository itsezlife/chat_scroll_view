import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_source_support.dart';

/// A signal the account sends without a value.
final class _Signal extends ChangeNotifier {
  void fire() => notifyListeners();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ValueNotifier<int?> baseline;
  late ChatReadGate gate;
  late ChatReadSink$Fake sink;
  late ChatReadTracker tracker;

  setUp(() {
    baseline = ValueNotifier(null);
    gate = ChatReadGate();
    sink = ChatReadSink$Fake();
    tracker = ChatReadTracker(
      baseline: baseline,
      gate: gate,
      sink: sink,
      isSelfMessage: TestMessage.isOwn,
    );
    addTearDown(() {
      tracker.dispose();
      gate.dispose();
      baseline.dispose();
    });
  });

  TestChatSource open({
    int count = 100,
    int? at,
    Set<int> own = const {},
    Set<int> omit = const {},
  }) {
    final source = TestChatSource(count, own: own, omit: omit);
    addTearDown(source.dispose);
    baseline.value = at;
    tracker.open(source);
    return source;
  }

  group('what is a read', () {
    test('the baseline the chat opens with is not', () {
      open(at: 40);
      expect(sink.reads, isEmpty);
    });

    test('an unknown baseline seeded after the open is not either', () {
      open();
      baseline.value = 99;
      expect(sink.reads, isEmpty);

      baseline.value = 100;
      expect(sink.reads.single.upTo, 100);
    });

    test('a move past it is, once per move', () {
      open(at: 40);
      baseline
        ..value = 42
        ..value = 45;
      expect(sink.reads.map((read) => read.upTo), [42, 45]);
    });

    test('a move back is not, nor the way up to where it was read', () {
      open(at: 40);
      baseline
        ..value = 45
        ..value = 41
        ..value = 45;
      expect(sink.reads.map((read) => read.upTo), [45]);
    });

    test('a baseline that went away starts over from the next one', () {
      open(at: 40);
      baseline
        ..value = null
        ..value = 60;
      expect(sink.reads, isEmpty);
      baseline.value = 61;
      expect(sink.reads.single.upTo, 61);
    });
  });

  // The state the chat is in when its baseline moves × whether it is a read.
  group('gate', () {
    const table = <(String, {bool app, bool route, bool preview, bool reads})>[
      ('seen', app: true, route: true, preview: false, reads: true),
      ('app hidden', app: false, route: true, preview: false, reads: false),
      ('route covered', app: true, route: false, preview: false, reads: false),
      ('in a preview', app: true, route: true, preview: true, reads: false),
    ];
    for (final (name, :app, :route, :preview, :reads) in table) {
      test('$name: ${reads ? 'reads' : 'waits, then catches up'}', () {
        final previewing = ValueNotifier(preview);
        addTearDown(previewing.dispose);
        gate
          ..appShown = app
          ..routeCurrent = route
          ..previewing = previewing;
        open(at: 40);

        baseline.value = 45;
        expect(sink.reads, hasLength(reads ? 1 : 0));
        expect(sink.isVisible, reads);

        gate
          ..appShown = true
          ..routeCurrent = true;
        previewing.value = false;
        expect(sink.reads.single.upTo, 45);
        expect(sink.isVisible, isTrue);
      });
    }

    test('a baseline that did not move reads nothing as the gate opens', () {
      open(at: 40);
      gate
        ..appShown = false
        ..appShown = true;
      expect(sink.reads, isEmpty);
    });
  });

  group('the incoming messages a read takes off the count', () {
    test('are those after the last read up to this one, by server id, own '
        'and unloaded ones left out', () {
      sink.serverIdOffset = 1000;
      open(at: 40, own: {42}, omit: {44});
      baseline.value = 45;
      expect(sink.reads.single.upTo, 1045);
      expect(sink.reads.single.incoming, {1041, 1043, 1045});
    });

    test('are counted over the last $_span rows of a long jump', () {
      open(count: _span + 200, at: 10);
      baseline.value = _span + 150;
      expect(sink.reads.single.incoming, hasLength(_span + 1));
      expect(sink.reads.single.incoming, isNot(contains(149)));
      expect(sink.reads.single.incoming, contains(150));
    });
  });

  test('a read the server cannot name yet goes with the next move', () {
    open(at: 40);
    sink.unnamed = true;
    baseline.value = 45;
    expect(sink.reads, isEmpty);

    sink.unnamed = false;
    baseline.value = 46;
    expect(sink.reads.single.upTo, 46);
    expect(sink.reads.single.incoming, {41, 42, 43, 44, 45, 46});
  });

  group('no chat to read', () {
    test('before the open, after the close, and an empty one', () {
      baseline
        ..value = 40
        ..value = 41;
      expect(sink.reads, isEmpty);

      open(at: 50);
      tracker.close();
      baseline.value = 55;
      expect(sink.reads, isEmpty);

      open(count: 0, at: 55);
      baseline.value = 60;
      expect(sink.reads, isEmpty);
    });

    test('an open again starts from its own baseline', () {
      open(at: 40);
      tracker.close();
      open(at: 60);
      expect(sink.reads, isEmpty);
      baseline.value = 61;
      expect(sink.reads.single.incoming, {61});
    });
  });

  group('hide and leave', () {
    test('hiding the app closes the gate, then sends what is held; showing '
        'it opens the gate', () {
      open(at: 40);
      sink.log.clear();
      tracker.appHidden();
      expect(gate.appShown, isFalse);
      expect(sink.log, ['visible: false', 'flush']);

      baseline.value = 45;
      tracker.appShown();
      expect(sink.log, [
        'visible: false',
        'flush',
        'read up to 45',
        'visible: true',
      ]);
    });

    test('hiding sends what is held under a covering route too', () {
      gate.routeCurrent = false;
      sink.log.clear();
      tracker.appHidden();
      expect(sink.log, ['flush']);
    });

    test('leaving sends what is held and hides the chat, once', () {
      open(at: 40);
      sink.log.clear();
      tracker
        ..dispose()
        ..dispose();
      expect(sink.log, ['flush', 'visible: false']);
      expect(tracker.isDisposed, isTrue);

      baseline.value = 60;
      tracker
        ..appHidden()
        ..appShown();
      expect(sink.log, hasLength(2));
    });
  });

  group('a history the account lost track of', () {
    late _Signal stale;
    late ChatScrollControllerRig rig;

    setUp(() {
      stale = _Signal();
      addTearDown(stale.dispose);
      rig = ChatScrollControllerRig();
      addTearDown(rig.dispose);
    });

    test('puts the boundary at the first unread after the read mark', () {
      final source = TestChatSource(100, own: {41});
      addTearDown(source.dispose);
      final boundary = rig.boundaryOf(source);
      baseline.value = 40;
      tracker.open(source, boundary: boundary, historyStale: stale);

      stale.fire();
      expect(boundary.value, 42);
    });

    test('with no read mark it is the newest; with neither, nothing', () {
      final source = TestChatSource(100);
      addTearDown(source.dispose);
      final boundary = rig.boundaryOf(source);
      tracker.open(source, boundary: boundary, historyStale: stale);
      stale.fire();
      expect(boundary.value, 99);

      final empty = TestChatSource(0);
      addTearDown(empty.dispose);
      final none = rig.boundaryOf(empty);
      tracker.open(empty, boundary: none, historyStale: stale);
      stale.fire();
      expect(none.value, isNull);
      expect(none.unseenFromId, isNull);
    });

    test('told while the chat was opening is asked for after it', () {
      final source = TestChatSource(100);
      addTearDown(source.dispose);
      final boundary = rig.boundaryOf(source);
      baseline.value = 40;
      tracker
        ..open(source, boundary: boundary)
        ..lookForUnread();
      expect(boundary.unseenFromId, 41);

      tracker.close();
      boundary.clear();
      tracker.lookForUnread();
      expect(boundary.unseenFromId, isNull, reason: 'closed');
    });

    test('is not heard after the close', () {
      final source = TestChatSource(100);
      addTearDown(source.dispose);
      final boundary = rig.boundaryOf(source);
      baseline.value = 40;
      tracker
        ..open(source, boundary: boundary, historyStale: stale)
        ..close();
      stale.fire();
      expect(boundary.value, isNull);
    });
  });
}

const int _span = ChatReadTracker.incomingSpan;
