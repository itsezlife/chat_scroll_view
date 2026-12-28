import 'dart:math';
import 'dart:ui';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

const _thumb = ContentKey.unicode('\u{1F44D}');
const _heart = ContentKey.unicode('\u{2764}');
const _custom = ContentKey.document('5368');

/// Picks the effects it was told to, in turn.
final class _Random implements Random {
  _Random(this.picks);

  final List<int> picks;
  int _next = 0;

  @override
  int nextInt(int max) => picks[_next++ % picks.length] % max;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

void main() {
  late EmojiInteractionSink$Fake sink;
  late EmojiInteractionBatcher batcher;

  setUp(() {
    sink = EmojiInteractionSink$Fake();
    batcher = EmojiInteractionBatcher(sink, random: _Random([0, 2, 1]));
    addTearDown(batcher.dispose);
  });

  bool tap(
    int messageId,
    int atMs, {
    ContentKey content = _thumb,
    ChatInlineGesture gesture = ChatInlineGesture.tap,
  }) => batcher.onActivated(
    ChatStickerActivated(
      messageId: messageId,
      content: content,
      gesture: gesture,
      stickerRect: const Rect.fromLTWH(10, 10, 100, 100),
      tapTime: Duration(milliseconds: atMs),
    ),
  );

  /// Taps message 7 at each of [times], in milliseconds, as they come.
  void tapAt(FakeAsync async, List<int> times) {
    var now = 0;
    for (final time in times) {
      async.elapse(Duration(milliseconds: time - now));
      now = time;
      tap(7, time);
    }
  }

  List<int> offsetsOf(EmojiInteractionBatch batch) => [
    for (final tap in batch.taps) tap.offset.inMilliseconds,
  ];

  group('one tap', () {
    test('is sent 500 ms after it', () {
      fakeAsync((async) {
        expect(tap(7, 1000), isTrue);
        async.elapse(const Duration(milliseconds: 499));
        expect(sink.sent, isEmpty);
        async.elapse(const Duration(milliseconds: 1));

        final batch = sink.sent.single;
        expect(batch.messageId, 7);
        expect(batch.emoticon, '\u{1F44D}');
        expect(batch.interaction, '{"v":1,"a":[{"i":1,"t":0.0}]}');
      });
    });

    test('that is no interaction is not taken, and not sent', () {
      fakeAsync((async) {
        expect(tap(7, 0, gesture: ChatInlineGesture.longPress), isFalse);
        expect(tap(7, 0, content: _custom), isFalse);
        sink.canInteract = false;
        expect(tap(7, 0), isFalse);
        async.elapse(const Duration(seconds: 2));
        expect(sink.sent, isEmpty);
      });
    });

    test('on a custom emoji with an effect is sent by its key', () {
      fakeAsync((async) {
        sink.customEffects = 1;
        expect(tap(7, 0, content: _custom), isTrue);
        async.elapse(const Duration(seconds: 1));
        expect(sink.sent.single.emoticon, _custom.encoded);
      });
    });
  });

  group('a run of taps on one message', () {
    test('is one batch, its offsets in seconds from the first', () {
      fakeAsync((async) {
        tapAt(async, [0, 300, 550]);
        async.elapse(const Duration(milliseconds: 500));
        expect(
          sink.sent.single.interaction,
          '{"v":1,"a":[{"i":1,"t":0.0},{"i":3,"t":0.3},{"i":2,"t":0.55}]}',
        );
      });
    });

    test('waits 500 ms from the last', () {
      fakeAsync((async) {
        tapAt(async, [0, 400]);
        async.elapse(const Duration(milliseconds: 499));
        expect(sink.sent, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(sink.sent, hasLength(1));
      });
    });

    test('is sent a second after the first however fast they come, and the '
        'rest starts a batch of its own', () {
      fakeAsync((async) {
        tapAt(async, [0, 300, 600, 900]);
        async.elapse(const Duration(milliseconds: 99));
        expect(sink.sent, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(offsetsOf(sink.sent.single), [0, 300, 600, 900]);

        tap(7, 1200);
        async.elapse(const Duration(seconds: 1));
        expect(sink.sent, hasLength(2));
        expect(offsetsOf(sink.sent.last), [0]);
      });
    });

    test('takes one tap of two at the same instant', () {
      fakeAsync((async) {
        tap(7, 1000);
        expect(tap(7, 1000), isTrue);
        async.elapse(const Duration(seconds: 1));
        expect(offsetsOf(sink.sent.single), [0]);
      });
    });
  });

  test('a tap on another message sends the batch at once', () {
    fakeAsync((async) {
      tap(7, 0);
      async.elapse(const Duration(milliseconds: 100));
      tap(8, 100, content: _heart);
      expect(sink.sent.map((batch) => batch.messageId), [7]);
      async.elapse(const Duration(milliseconds: 500));
      expect(sink.sent.map((batch) => batch.messageId), [7, 8]);
      expect(sink.sent.last.emoticon, '\u{2764}');
    });
  });

  test('the dispose drops the batch, and nothing is taken after it', () {
    fakeAsync((async) {
      tap(7, 0);
      batcher.dispose();
      expect(batcher.isDisposed, isTrue);
      expect(tap(7, 100), isFalse);
      async.elapse(const Duration(seconds: 2));
      expect(sink.sent, isEmpty);
    });
  });
}
