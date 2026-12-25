import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reading_position.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const band = ChatCenterBand(messageId: 100, offsetFromMessageTop: 12);

  group('policy', () {
    // One row per viewport state: what the record of the chat becomes.
    final rows =
        <
          ({
            String state,
            ChatCenterBand? band,
            bool atTail,
            int? readMark,
            ChatReadingPositionUpdate expected,
          })
        >[
          (
            state: 'no message under the ray (detached, empty)',
            band: null,
            atTail: false,
            readMark: 200,
            expected: const ChatReadingPositionUpdate.none(),
          ),
          (
            state: 'no message under the ray at the tail',
            band: null,
            atTail: true,
            readMark: 200,
            expected: const ChatReadingPositionUpdate.none(),
          ),
          (
            state: 'at the tail',
            band: band,
            atTail: true,
            readMark: 200,
            expected: const ChatReadingPositionUpdate.clear(),
          ),
          (
            state: 'in read history',
            band: band,
            atTail: false,
            readMark: 200,
            expected: const ChatReadingPositionUpdate.save(band),
          ),
          (
            state: 'on the read mark itself',
            band: band,
            atTail: false,
            readMark: 100,
            expected: const ChatReadingPositionUpdate.save(band),
          ),
          (
            state: 'past the read mark (unread zone)',
            band: band,
            atTail: false,
            readMark: 99,
            expected: const ChatReadingPositionUpdate.clear(),
          ),
          (
            state: 'without a read mark',
            band: band,
            atTail: false,
            readMark: null,
            expected: const ChatReadingPositionUpdate.save(band),
          ),
        ];

    for (final row in rows) {
      test('viewport ${row.state}', () {
        expect(
          ChatReadingPositionPolicy.onViewport(
            centerBand: row.band,
            atTail: row.atTail,
            readMark: row.readMark,
          ),
          row.expected,
        );
      });
    }

    test('a saved band restores unless it lies past the last read', () {
      expect(ChatReadingPositionPolicy.restores(band, lastRead: 200), isTrue);
      expect(ChatReadingPositionPolicy.restores(band, lastRead: 100), isTrue);
      expect(ChatReadingPositionPolicy.restores(band, lastRead: null), isTrue);
      expect(ChatReadingPositionPolicy.restores(band, lastRead: 99), isFalse);
    });
  });

  group('keeper', () {
    const chatId = ChatId('backend.1');
    const other = ChatCenterBand(messageId: 120, offsetFromMessageTop: 4);

    late FakeKeyValueStore storage;
    late ChatCenterBandStore store;
    late ValueNotifier<ChatCenterBand?> centerBand;
    late ValueNotifier<bool> atTail;
    late ValueNotifier<int?> readMark;

    setUp(() {
      storage = FakeKeyValueStore();
      store = ChatCenterBandStore(storage);
      centerBand = ValueNotifier<ChatCenterBand?>(null);
      atTail = ValueNotifier<bool>(false);
      readMark = ValueNotifier<int?>(200);
    });

    tearDown(() {
      centerBand.dispose();
      atTail.dispose();
      readMark.dispose();
    });

    ChatReadingPositionKeeper keep({ChatCenterBand? saved}) =>
        ChatReadingPositionKeeper(
          store: store,
          chatId: chatId,
          saved: saved,
          centerBand: centerBand,
          isAtTail: atTail,
          readMark: readMark,
        );

    test('scrolling writes the band once the viewport rests', () {
      fakeAsync((async) {
        final keeper = keep();
        centerBand.value = band;
        async.elapse(ChatReadingPositionKeeper.idle ~/ 2);
        centerBand.value = other;
        async.elapse(ChatReadingPositionKeeper.idle ~/ 2);
        expect(storage.writeCount, 0, reason: 'still moving');

        async.elapse(ChatReadingPositionKeeper.idle);
        expect(storage.writeCount, 1);
        keeper.dispose();
        async.flushMicrotasks();
        expect(storage.writeCount, 1, reason: 'nothing new to write');
      });
    });

    test('leaving keeps the last position seen while the viewport was '
        'attached', () async {
      final keeper = keep();
      centerBand.value = band;
      // The viewport detaches before the screen is disposed.
      centerBand.value = null;
      atTail.value = false;
      keeper.dispose();

      expect(await ChatCenterBandStore(storage).read(chatId), band);
    });

    test('an app hide writes at once', () async {
      final keeper = keep();
      addTearDown(keeper.dispose);
      centerBand.value = band;

      keeper.flush();

      expect(await ChatCenterBandStore(storage).read(chatId), band);
    });

    test('reaching the tail drops the saved band', () async {
      await store.write(chatId, band);
      final keeper = keep(saved: band);
      centerBand.value = band;
      atTail.value = true;
      keeper.dispose();

      expect(await ChatCenterBandStore(storage).read(chatId), isNull);
    });

    test('stopping in the unread zone drops the saved band; reading it '
        'saves the band again', () async {
      await store.write(chatId, other);
      readMark.value = 99;
      final keeper = keep(saved: other);
      centerBand.value = band;
      keeper.flush();
      expect(await ChatCenterBandStore(storage).read(chatId), isNull);

      readMark.value = 140;
      keeper.dispose();
      expect(await ChatCenterBandStore(storage).read(chatId), band);
    });

    test('the restored band is not written again', () async {
      await store.write(chatId, band);
      final writes = storage.writeCount;
      final keeper = keep(saved: band);
      centerBand.value = band;
      keeper.dispose();

      expect(storage.writeCount, writes);
    });

    test('a failed write is logged, not thrown', () async {
      final keeper = keep();
      centerBand.value = band;
      storage.failure = Exception('disk full');

      keeper.dispose();
      await Future<void>.delayed(Duration.zero);
    });
  });
}
