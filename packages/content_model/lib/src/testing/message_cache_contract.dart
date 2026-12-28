import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// The behaviour every [MessageCache] must have, as a test suite to run
/// against an implementation.
abstract final class MessageCacheContract {
  /// Runs the [MessageCache] contract against the caches [create] returns.
  ///
  /// [create] is called once per test and must return an empty cache, so
  /// tests do not leak into each other; [close], when given, releases it
  /// after the test. Run it from the test file of every adapter.
  static void run(
    FutureOr<MessageCache> Function() create, {
    FutureOr<void> Function(MessageCache cache)? close,
  }) {
    group('MessageCache contract', () {
      late MessageCache cache;
      const chat = CachedChatId('chat.1');
      const other = CachedChatId('chat.2');

      setUp(() async => cache = await create());
      tearDown(() async => close?.call(cache));

      CachedMessage message(int id, {String body = 'b', int edits = 0}) =>
          CachedMessage(
            id: id,
            sender: 'user$id',
            createdAt: DateTime.utc(2026, 1, 1, 0, 0, id),
            updatedAt: DateTime.utc(2026, 1, 1, 0, 0, id + edits),
            body: '$body$id',
          );

      test('reads an unknown chat as no messages, incomplete', () async {
        final span = await cache.read(chat, 0, 63);

        expect(span.messages, isEmpty);
        expect(span.complete, isFalse);
      });

      test('reads a written span back, complete, ascending', () async {
        await cache.write(chat, 0, 63, [message(5), message(2), message(9)]);

        final span = await cache.read(chat, 0, 63);

        expect(span.messages, [message(2), message(5), message(9)]);
        expect(span.complete, isTrue);
      });

      test('keeps every field exactly, as an instant', () async {
        final awkward = CachedMessage(
          id: 7,
          sender: 'Ünï "quoted"',
          createdAt: DateTime.fromMicrosecondsSinceEpoch(1234567, isUtc: true),
          updatedAt: DateTime.fromMicrosecondsSinceEpoch(7654321),
          body: '{"text":"\u{1F44D}\u{1F3FB} line\nbreak \u0000"}',
        );
        await cache.write(chat, 0, 63, [awkward]);

        final [read] = (await cache.read(chat, 0, 63)).messages;

        expect(read, awkward);
        expect(read.body, awkward.body);
        expect(read.sender, awkward.sender);
      });

      test('keeps the reactions of a message, and their absence', () async {
        final reactions = MessageReactions(
          const [
            ReactionCount(
              Reaction.emoji('\u{1F44D}'),
              count: 3,
              chosenOrder: 0,
            ),
            ReactionCount(Reaction.custom(ContentKey.document('d1')), count: 1),
          ],
          recent: [
            Reactor(
              user: const UserId(7),
              reaction: const Reaction.emoji('\u{1F44D}'),
              date: DateTime.fromMicrosecondsSinceEpoch(1234567, isUtc: true),
              unread: true,
            ),
          ],
          canSeeList: true,
        );
        await cache.write(chat, 0, 63, [
          message(1).withReactions(reactions),
          message(2),
        ]);
        await cache.put(chat, [message(3).withReactions(reactions)]);

        expect((await cache.read(chat, 0, 63)).messages, [
          message(1).withReactions(reactions),
          message(2),
          message(3).withReactions(reactions),
        ]);

        await cache.put(chat, [message(3)]);

        final [read] = (await cache.read(chat, 3, 3)).messages;
        expect(read.reactions, isNull, reason: 'a put replaces the whole row');
      });

      test('keeps whether the content was opened', () async {
        await cache.write(chat, 0, 63, [
          message(1).withContentOpened(),
          message(2),
        ]);
        await cache.put(chat, [message(3).withContentOpened()]);

        expect((await cache.read(chat, 0, 63)).messages, [
          message(1).withContentOpened(),
          message(2),
          message(3).withContentOpened(),
        ]);

        await cache.put(chat, [message(3)]);

        final [read] = (await cache.read(chat, 3, 3)).messages;
        expect(
          read.contentOpened,
          isFalse,
          reason: 'a put replaces the whole row',
        );
      });

      test('keeps when the content was opened, to the microsecond', () async {
        final at = DateTime.utc(2026, 1, 1, 12, 0, 0, 1, 7);
        await cache.write(chat, 0, 63, [
          message(1).withContentOpened(at: at),
          message(2).withContentOpened(),
        ]);

        final [timed, untimed] = (await cache.read(chat, 0, 63)).messages;
        expect(timed.contentOpenedAt?.isAtSameMomentAs(at), isTrue);
        expect(untimed.contentOpened, isTrue);
        expect(untimed.contentOpenedAt, isNull);
      });

      test('a sub-span of a written span is complete', () async {
        await cache.write(chat, 0, 127, [message(3), message(70)]);

        final span = await cache.read(chat, 64, 127);

        expect(span.messages, [message(70)]);
        expect(span.complete, isTrue);
      });

      test('adjacent written spans make one complete span', () async {
        await cache.write(chat, 0, 63, [message(1)]);
        await cache.write(chat, 64, 127, [message(64)]);

        final span = await cache.read(chat, 0, 127);

        expect(span.messages, [message(1), message(64)]);
        expect(span.complete, isTrue);
      });

      test('a span over a hole is incomplete, with what it holds', () async {
        await cache.write(chat, 0, 63, [message(1)]);
        await cache.write(chat, 128, 191, [message(130)]);

        final span = await cache.read(chat, 0, 191);

        expect(span.messages, [message(1), message(130)]);
        expect(span.complete, isFalse);
      });

      test('a write replaces the span: a message it leaves out is gone, a '
          'changed one changes', () async {
        await cache.write(chat, 0, 63, [message(1), message(2), message(3)]);
        await cache.write(chat, 0, 63, [message(1), message(3, edits: 1)]);

        final span = await cache.read(chat, 0, 63);

        expect(span.messages, [message(1), message(3, edits: 1)]);
        expect(span.complete, isTrue);
      });

      test('a write leaves messages outside its span alone', () async {
        await cache.write(chat, 0, 127, [message(1), message(100)]);
        await cache.write(chat, 64, 127, const []);

        expect((await cache.read(chat, 0, 63)).messages, [message(1)]);
        expect((await cache.read(chat, 0, 127)).complete, isTrue);
      });

      test('put stores messages without making their span complete', () async {
        await cache.put(chat, [message(4), message(8)]);

        final span = await cache.read(chat, 0, 63);

        expect(span.messages, [message(4), message(8)]);
        expect(span.complete, isFalse);
      });

      test('put into a complete span replaces the message and keeps the span '
          'complete', () async {
        await cache.write(chat, 0, 63, [message(4)]);
        await cache.put(chat, [message(4, edits: 2), message(5)]);

        final span = await cache.read(chat, 0, 63);

        expect(span.messages, [message(4, edits: 2), message(5)]);
        expect(span.complete, isTrue);
      });

      test('delete leaves tombstones that are never read', () async {
        await cache.write(chat, 0, 63, [message(1), message(2)]);
        await cache.delete(chat, [2, 40]);

        final span = await cache.read(chat, 0, 63);

        expect(span.messages, [message(1)]);
        expect(span.complete, isTrue);
      });

      test('a put or a write brings a tombstone back', () async {
        await cache.write(chat, 0, 63, [message(1), message(2)]);
        await cache.delete(chat, [1, 2]);
        await cache.put(chat, [message(1)]);
        await cache.write(chat, 0, 63, [message(1), message(2)]);

        expect((await cache.read(chat, 0, 63)).messages, [
          message(1),
          message(2),
        ]);
      });

      test('keeps chats apart', () async {
        await cache.write(chat, 0, 63, [message(1)]);
        await cache.put(other, [message(2)]);

        final mine = await cache.read(chat, 0, 63);
        final theirs = await cache.read(other, 0, 63);

        expect(mine.messages, [message(1)]);
        expect(theirs.messages, [message(2)]);
        expect(theirs.complete, isFalse);
      });

      test('reads bounds back, and null for a chat without', () async {
        const bounds = CachedChatBounds(
          oldestId: 1,
          newestId: 90,
          reachedOldest: true,
        );
        await cache.writeBounds(chat, bounds);

        expect(await cache.readBounds(chat), bounds);
        expect(await cache.readBounds(other), isNull);
      });

      test('a later bounds write replaces the earlier', () async {
        await cache.writeBounds(chat, const CachedChatBounds(newestId: 4));
        await cache.writeBounds(
          chat,
          const CachedChatBounds(reachedOldest: true, reachedNewest: true),
        );

        expect(
          await cache.readBounds(chat),
          const CachedChatBounds(reachedOldest: true, reachedNewest: true),
        );
      });

      test(
        'reads a catch-up cursor back, and null for a chat without',
        () async {
          await cache.writeCursor(chat, 'c1');
          await cache.writeCursor(chat, 'c2');

          expect(await cache.readCursor(chat), 'c2');
          expect(await cache.readCursor(other), isNull);
        },
      );

      test('the cursor and the bounds are kept apart', () async {
        await cache.writeCursor(chat, 'c1');
        await cache.writeBounds(chat, const CachedChatBounds(newestId: 4));
        await cache.writeCursor(chat, 'c2');

        expect(
          await cache.readBounds(chat),
          const CachedChatBounds(newestId: 4),
        );
        expect(await cache.readCursor(chat), 'c2');
        expect(await cache.readBounds(other), isNull);
        await cache.writeCursor(other, 'c3');
        expect(await cache.readBounds(other), isNull);
      });

      test('lists every chat it holds anything of', () async {
        const third = CachedChatId('chat.3');
        expect(await cache.readChats(), isEmpty);

        await cache.put(chat, [message(1)]);
        await cache.writeBounds(other, const CachedChatBounds(newestId: 1));
        await cache.writeCursor(third, 'c');

        expect(await cache.readChats(), unorderedEquals([chat, other, third]));
        await cache.clearChat(other);
        expect(await cache.readChats(), unorderedEquals([chat, third]));
      });

      test('clearChat drops one chat whole and leaves the others', () async {
        await cache.write(chat, 0, 63, [message(1)]);
        await cache.writeBounds(chat, const CachedChatBounds(newestId: 1));
        await cache.writeCursor(chat, 'c');
        await cache.write(other, 0, 63, [message(2)]);
        await cache.writeCursor(other, 'd');

        await cache.clearChat(chat);

        final mine = await cache.read(chat, 0, 63);
        expect(mine.messages, isEmpty);
        expect(mine.complete, isFalse);
        expect(await cache.readBounds(chat), isNull);
        expect(await cache.readCursor(chat), isNull);
        expect((await cache.read(other, 0, 63)).complete, isTrue);
        expect(await cache.readCursor(other), 'd');
      });

      test('clear drops every chat', () async {
        await cache.write(chat, 0, 63, [message(1)]);
        await cache.writeBounds(other, const CachedChatBounds(newestId: 1));
        await cache.writeCursor(other, 'c');

        await cache.clear();

        expect((await cache.read(chat, 0, 63)).complete, isFalse);
        expect(await cache.readBounds(other), isNull);
        expect(await cache.readCursor(other), isNull);
        expect(await cache.readChats(), isEmpty);
      });

      group('rejects', () {
        test('a span read backwards', () async {
          await expectLater(cache.read(chat, 10, 9), throwsArgumentError);
        });

        test('a written message outside its span', () async {
          await expectLater(
            cache.write(chat, 0, 63, [message(64)]),
            throwsArgumentError,
          );
          expect((await cache.read(chat, 0, 63)).complete, isFalse);
        });

        test('an id twice in one write or put', () async {
          await expectLater(
            cache.write(chat, 0, 63, [message(1), message(1)]),
            throwsArgumentError,
          );
          await expectLater(
            cache.put(chat, [message(1), message(1)]),
            throwsArgumentError,
          );
          expect((await cache.read(chat, 0, 63)).messages, isEmpty);
        });

        test('an empty chat id', () async {
          await expectLater(
            cache.read(const CachedChatId(''), 0, 1),
            throwsArgumentError,
          );
        });
      });
    });
  }
}
