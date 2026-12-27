import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../open/chat_source_support.dart';

/// Everything a control stands on, and what its listeners heard.
final class _Rig {
  _Rig({
    int count = 100,
    int? at,
    Set<int> own = const {},
    this.serverUnread,
    bool Function()? onPress,
  }) : source = TestChatSource(count, own: own),
       baseline = ValueNotifier(at) {
    control = PageDownController(
      viewport: viewport,
      dataSource: source,
      baseline: baseline,
      isSelfMessage: TestMessage.isOwn,
      reading: reading,
      serverUnread: serverUnread,
      onPress: onPress,
      frames: frames,
    );
    control
      ..addListener(() => heard.add(control.value))
      ..addShownListener(shown.add);
    addTearDown(dispose);
  }

  final TestChatSource source;
  final ValueNotifier<int?> baseline;
  final ValueNotifier<int?>? serverUnread;
  final viewport = PageDownViewport$Fake();
  final frames = PageDownFrames$Fake();
  final reading = ValueNotifier(true);
  late final PageDownController control;
  final heard = <PageDownState>[];
  final shown = <bool>[];

  PageDownState get value => control.value;

  // Reads as an event of the list in a cascade of them.
  // ignore: use_setters_to_change_properties
  void show(ChatVisibleRange range) => viewport.visibleRange.value = range;

  /// Lays the chat out at [range] and lets it stand still.
  void open(ChatVisibleRange range) {
    show(range);
    frames.pump();
  }

  /// Opens in the middle of read history, nothing unread.
  void openRead() => open(PageDownViewport$Fake.rangeOf(40, 50));

  /// A drag of [pixels] toward newer messages (older when negative).
  void drag(double pixels) => viewport
    ..emit(const ChatUserDragStart())
    ..emit(ChatViewportScrolled(-pixels));

  void dispose() {
    control.dispose();
    viewport.dispose();
    source.dispose();
    baseline.dispose();
    reading.dispose();
  }
}

void main() {
  const range = PageDownViewport$Fake.rangeOf;
  const settling = PageDownState.settling;
  const hidden = PageDownState.hidden;
  const leaving = PageDownState.leaving;
  const shown = PageDownState.shown;

  group('where it starts', () {
    test('an unknown baseline is the newest message', () {
      final rig = _Rig();
      expect(rig.baseline.value, 99);
      expect(rig.value, settling());
    });

    test('a baseline of its own does as well', () {
      final viewport = PageDownViewport$Fake();
      final source = TestChatSource(10);
      final control = PageDownController(
        viewport: viewport,
        dataSource: source,
        frames: PageDownFrames$Fake(),
      );
      expect(control.baseline.value, 9);
      control.dispose();
      viewport.dispose();
      source.dispose();
    });

    test('the first message of an empty chat, off the tail, is unread', () {
      final rig = _Rig(count: 0);
      expect(rig.baseline.value, isNull);
      rig.open(range(0, 0));
      rig.source
        ..upsertMessage(TestMessage(0))
        ..seedBoundaries(oldestKnownId: 0, newestKnownId: 0);
      expect(rig.value, shown(count: 1));
    });
  });

  group('the open', () {
    test('stays away until the rows stand still, then reads those in view', () {
      final rig = _Rig(at: 90)..show(range(80, 95, lastShown: .4));
      expect(rig.value, settling(count: 9));

      rig
        ..show(range(80, 95))
        ..frames.pump();
      expect(rig.value, settling(count: 9), reason: 'the last row moved');
      expect(rig.baseline.value, 90);

      rig.frames.pump();
      expect(rig.baseline.value, 95);
      expect(rig.value, shown(count: 4));
    });

    test('with all unread in view it never shows', () {
      final rig = _Rig(at: 96)..open(range(85, 99));
      expect(rig.baseline.value, 99);
      expect(rig.shown, isEmpty);
      expect(rig.value, hidden());
    });

    test('two unread rows, both in view, are read', () {
      final rig = _Rig(at: 97)..open(range(90, 99));
      expect(rig.baseline.value, 99);
      expect(rig.value, hidden());
    });

    test('with tall unread rows, it reads the one that fills the screen', () {
      final rig = _Rig(at: 97)
        ..open(
          range(
            96,
            98,
            lastHeight: 800,
            next: (id: 98, visibleFraction: 1, height: 800),
          ),
        );
      expect(rig.baseline.value, 98);
      expect(rig.value, shown(count: 1));
    });

    test('at the start of a backlog it reads the rows in view', () {
      final rig = _Rig(at: 50)..open(range(45, 52));
      expect(rig.baseline.value, 52);
      expect(rig.value, shown(count: 47));
    });

    test('at the tail it reads the rows in view, no more', () {
      final rig = _Rig(at: 97);
      rig.viewport.isAtTail.value = true;
      rig
        ..open(range(90, 99, lastHeight: 200, lastShown: .6))
        ..frames.pump(4);
      expect(rig.baseline.value, 98);
      expect(rig.value, isNot(isA<PageDownState$Shown>()));

      rig.viewport.isAtTail.value = false;
      expect(rig.value, shown(count: 1), reason: 'the count comes back');
    });

    test('a jump into history settles again; one to the newest does not', () {
      final rig = _Rig(at: 90)..open(range(80, 84));
      expect(rig.value, shown(count: 9));
      rig.viewport.emit(const ChatProgrammaticJump(10));
      expect(rig.value, settling(count: 9));
      rig.open(range(8, 12));
      expect(rig.value, shown(count: 9));
      rig.viewport.emit(const ChatProgrammaticJump(99));
      expect(rig.value, shown(count: 9));
    });
  });

  group('scrolling with nothing unread', () {
    test('shows past 100 pixels toward newer in all, not at 100', () {
      final rig = _Rig()
        ..openRead()
        ..drag(60)
        ..drag(40);
      expect(rig.value, hidden());
      rig.drag(1);
      expect(rig.value, shown());
      expect(rig.shown, [true]);
    });

    test('a turn toward older sends it away and starts the count again', () {
      final rig = _Rig()
        ..openRead()
        ..drag(120)
        ..drag(-1);
      expect(rig.value, hidden());
      rig
        ..drag(90)
        ..drag(-1)
        ..drag(90);
      expect(rig.value, hidden());
    });

    test('toward older it never shows', () {
      final rig = _Rig()
        ..openRead()
        ..drag(-500);
      expect(rig.value, hidden());
    });

    test('the tail sends it away on the first frame there', () {
      final rig = _Rig()
        ..openRead()
        ..drag(120);
      rig.viewport.isAtTail.value = true;
      expect(rig.value, hidden());
    });
  });

  group('unread messages', () {
    test('off the tail call for it, and keep it on the way to older', () {
      final rig = _Rig()..openRead();
      rig.source.insertMessage(TestMessage(100));
      expect(rig.value, shown(count: 1));
      rig.drag(-300);
      expect(rig.value, shown(count: 1));
    });

    test('that come at the tail are seen', () {
      final rig = _Rig()..open(range(90, 99));
      rig.viewport.isAtTail.value = true;
      rig.frames.pump();
      rig.source.insertMessage(TestMessage(100));
      expect(rig.baseline.value, 100);
      rig.viewport.isAtTail.value = false;
      expect(rig.value, hidden());
    });

    test('an own one reads the chat', () {
      final rig = _Rig(at: 90)..open(range(80, 84));
      expect(rig.value, shown(count: 9));
      rig.source.insertMessage(TestMessage(100, own: true));
      expect(rig.baseline.value, 100);
      expect(rig.value.count, 0);
    });

    test('count as the server does while it counts fewer', () {
      final server = ValueNotifier<int?>(null);
      addTearDown(server.dispose);
      final rig = _Rig(at: 50, serverUnread: server)..open(range(40, 44));
      expect(rig.value, shown(count: 49));
      server.value = 30;
      expect(rig.value, shown(count: 30));
      server.value = 70;
      expect(rig.value, shown(count: 49));
    });
  });

  group('reading by scrolling', () {
    test('counts each row once as it comes into view', () {
      final rig = _Rig(at: 50)..open(range(40, 44));
      final writes = <int?>[];
      rig.baseline.addListener(() => writes.add(rig.baseline.value));
      rig
        ..drag(10)
        ..show(range(45, 51, lastShown: .5))
        ..show(range(45, 51, lastShown: .8))
        ..show(range(45, 51, lastShown: .9))
        ..show(range(45, 51, lastShown: .6))
        ..show(range(45, 51, lastShown: .8))
        ..show(range(46, 53));
      expect(writes, [51, 53]);
      expect(rig.value, shown(count: 46));
    });

    test('counts a tall row as it leaves over the top', () {
      final rig = _Rig(at: 10)
        ..open(range(10, 11, height: 800, lastShown: .5))
        ..drag(10)
        ..show(range(11, 11, height: 800, lastShown: .7));
      expect(rig.baseline.value, 10);
      rig
        ..show(range(11, 12, height: 800, lastShown: .1))
        ..show(range(12, 12, height: 800, lastShown: .7));
      expect(rig.baseline.value, 11);
    });

    test('rows that come into view with no scroll are read once they stand '
        'still', () {
      final rig = _Rig(at: 50)
        ..open(range(40, 44))
        ..show(range(45, 55));
      expect(rig.baseline.value, 50);
      rig.frames.pump(2);
      expect(rig.baseline.value, 55);
    });

    test('the tail reads the rest at once after a scroll', () {
      final rig = _Rig(at: 50)
        ..open(range(40, 44))
        ..drag(10);
      rig.viewport.isAtTail.value = true;
      expect(rig.baseline.value, 99);
      expect(rig.value, hidden());
    });
  });

  test('a tail flag up for one frame reads nothing and brings it back', () {
    final rig = _Rig(at: 97)
      ..open(range(90, 98, lastHeight: 200, lastShown: .5));
    rig.viewport.isAtTail.value = true;
    expect(rig.value, hidden(count: 2));
    rig.viewport.isAtTail.value = false;
    rig.source.seedBoundaries(newestKnownId: 100);
    expect(rig.baseline.value, 97);
    expect(rig.value, shown(count: 3));
  });

  // Where the list stands × whether the chat can be seen, for a message
  // that comes there; then the chat is seen again.
  group('unseen', () {
    test('a message at the tail waits, and is read once seen', () {
      final rig = _Rig()..open(range(90, 99));
      rig.viewport.isAtTail.value = true;
      rig.frames.pump();
      rig.reading.value = false;
      rig.source.insertMessage(TestMessage(100));
      expect(rig.baseline.value, 99);
      rig.reading.value = true;
      expect(rig.baseline.value, 100);
    });

    test('an own message counts all the same', () {
      final rig = _Rig()..openRead();
      rig.reading.value = false;
      rig.source.insertMessage(TestMessage(100, own: true));
      expect(rig.baseline.value, 100);
    });

    test('a chat opened unseen reads as an open does once seen, even after '
        'a scroll', () {
      for (final scrolled in [false, true]) {
        final rig = _Rig(at: 90);
        rig.reading.value = false;
        rig.open(range(80, 95));
        if (scrolled) rig.drag(10);
        expect(rig.baseline.value, 90);
        rig.reading.value = true;
        expect(rig.baseline.value, 95, reason: 'scrolled: $scrolled');
        expect(rig.value, shown(count: 4));
      }
    });

    test('a chat scrolled before reads the rows in view once seen', () {
      final rig = _Rig(at: 50)
        ..open(range(40, 44))
        ..drag(10);
      rig.reading.value = false;
      rig.show(range(45, 55));
      expect(rig.baseline.value, 50);
      rig.reading.value = true;
      expect(rig.baseline.value, 55);
      rig.show(range(46, 56));
      expect(rig.baseline.value, 56);
    });
  });

  group('a press', () {
    test('goes to the newest, leaves at once with its badge, and reads the '
        'chat as it lands', () {
      fakeAsync((async) {
        final rig = _Rig(at: 50)..open(range(40, 44));
        rig.heard.clear();
        unawaited(rig.control.press());
        expect(rig.viewport.flights, [99]);
        expect(rig.value, leaving(count: 49));

        // A row read on the way does not empty the badge.
        async.elapse(const Duration(milliseconds: 100));
        rig.viewport.land();
        async.flushMicrotasks();
        expect(rig.baseline.value, 99);
        expect(rig.value, leaving(count: 49));

        async.elapse(const Duration(milliseconds: 180));
        expect(rig.value, hidden());
        expect(rig.heard, [leaving(count: 49), hidden()]);
        expect(rig.shown, [true, false]);
      });
    });

    test('a burst of presses flies once', () {
      fakeAsync((async) {
        final rig = _Rig(at: 50)..open(range(40, 44));
        for (var tap = 0; tap < 5; tap++) {
          unawaited(rig.control.press());
        }
        expect(rig.viewport.flights, [99]);

        rig.viewport.land();
        async.flushMicrotasks();
        rig.viewport.isAtTail.value = false;
        unawaited(rig.control.press());
        expect(rig.viewport.flights, [99, 99], reason: 'the next one counts');
        rig.viewport.land();
        async.elapse(const Duration(seconds: 1));
      });
    });

    test('stopped by a drag reads nothing more and shows again', () {
      fakeAsync((async) {
        final rig = _Rig(at: 50)..open(range(40, 44));
        unawaited(rig.control.press());
        rig.viewport.stop();
        async.flushMicrotasks();
        rig.frames.pump();
        expect(rig.baseline.value, 50);
        expect(rig.value, shown(count: 49));
        async.elapse(const Duration(seconds: 1));
        expect(rig.value, shown(count: 49));
      });
    });

    test('the tail told a frame after the landing still reads the chat', () {
      fakeAsync((async) {
        final rig = _Rig(at: 50)..open(range(40, 44));
        unawaited(rig.control.press());
        rig.viewport.emit(const ChatAnimateEnd(99, path: AnimateToPath.stitch));
        expect(rig.baseline.value, 50);
        rig.viewport.isAtTail.value = true;
        rig.frames.pump();
        expect(rig.baseline.value, 99);
        rig.viewport.land();
        async.elapse(const Duration(seconds: 1));
        expect(rig.value, hidden());
      });
    });

    test('the host may take, going elsewhere', () {
      var asked = 0;
      final rig = _Rig(
        at: 50,
        onPress: () {
          asked++;
          return true;
        },
      )..open(range(40, 44));
      unawaited(rig.control.press());
      expect(asked, 1);
      expect(rig.viewport.flights, isEmpty);
      expect(rig.value, shown(count: 49));
    });

    test('in an empty chat does nothing', () {
      final rig = _Rig(count: 0);
      unawaited(rig.control.press());
      expect(rig.viewport.flights, isEmpty);
    });
  });

  test('a flight to the newest it did not start sends it away too', () {
    final rig = _Rig(at: 50)..open(range(40, 44));
    rig.viewport.emit(const ChatAnimateStart(99, Duration.zero));
    expect(rig.value, leaving(count: 49));
    rig.viewport.isAtTail.value = true;
    rig.viewport.emit(const ChatAnimateEnd(99, path: AnimateToPath.close));
    expect(rig.value, hidden());
  });

  group('listeners', () {
    test('hear a change made while a frame is built after it', () {
      final rig = _Rig()..openRead();
      rig.heard.clear();
      rig.frames.isBuilding = true;
      rig.source.insertMessage(TestMessage(100));
      expect(rig.heard, isEmpty);
      rig.frames.pump();
      expect(rig.heard, [shown(count: 1)]);
    });

    test('added twice hear once, and nothing the badge does not change', () {
      final rig = _Rig()..openRead();
      var heard = 0;
      void listener() => heard++;
      rig.control
        ..addListener(listener)
        ..addListener(listener);
      rig.show(range(41, 51));
      expect(heard, 0);
      rig.source.insertMessage(TestMessage(100));
      expect(heard, 1);
    });

    test('of coming and going do not hear the badge', () {
      final rig = _Rig()..openRead();
      rig.source
        ..insertMessage(TestMessage(100))
        ..insertMessage(TestMessage(101));
      expect(rig.shown, [true]);
    });
  });

  test('after the dispose nothing is heard, read or followed', () {
    fakeAsync((async) {
      final rig = _Rig(at: 50)..open(range(40, 44));
      unawaited(rig.control.press());
      rig.heard.clear();
      rig.control
        ..dispose()
        ..dispose();
      expect(rig.control.isDisposed, isTrue);
      expect(rig.viewport.isListened, isFalse);

      rig.viewport.land();
      rig.source.insertMessage(TestMessage(100));
      unawaited(rig.control.press());
      rig.frames.pump(3);
      async.elapse(const Duration(seconds: 1));
      expect(rig.viewport.flights, [99]);
      expect(rig.baseline.value, 50);
      expect(rig.heard, isEmpty);
    });
  });
}
