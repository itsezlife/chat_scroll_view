import 'dart:async';
import 'dart:typed_data';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// The behaviour every [SyncStore] must have, as a test suite to run
/// against an implementation.
abstract final class SyncStoreContract {
  /// Runs the [SyncStore] contract against the stores [create] returns.
  ///
  /// [create] is called once per test and must return an empty store, so
  /// tests do not leak into each other; [close], when given, releases it
  /// after the test. [refuseWrites] makes the storage refuse to store the
  /// sync state from then on, the last thing an [SyncStore.apply] writes, or
  /// refuse the whole apply; without it the test of a failed apply is
  /// skipped. Run it from the test file of every adapter.
  static void run(
    FutureOr<SyncStore> Function() create, {
    FutureOr<void> Function(SyncStore store)? refuseWrites,
    FutureOr<void> Function(SyncStore store)? close,
  }) {
    group('SyncStore contract', () {
      late SyncStore store;
      const a = CachedChatId('chat.a');
      const b = CachedChatId('chat.b');
      const c = CachedChatId('chat.c');

      setUp(() async => store = await create());
      tearDown(() async => close?.call(store));

      DateTime at(int minute) => DateTime.utc(2026, 12, 7, 10, minute);

      SyncState state(int pts) => SyncState(pts: pts, date: at(pts));

      CachedMessage message(int id) => CachedMessage(
        id: id,
        sender: 'user$id',
        createdAt: at(id),
        updatedAt: at(id),
        body: 'body$id',
      );

      ChatSummary summary(CachedChatId chat, {int topAt = 0, int unread = 0}) =>
          ChatSummary(
            chat: chat,
            title: 'title of $chat',
            topMessage: ChatTopMessage(
              id: topAt,
              sender: 'u',
              date: at(topAt),
              preview: MessagePreview.text('preview'),
              outgoing: false,
            ),
            unreadCount: unread,
          );

      Future<List<int>> messageIds(CachedChatId chat) async => [
        for (final m in (await store.messages.read(chat, 0, 1000)).messages)
          m.id,
      ];

      Future<List<CachedMessage>> contentOf(MessageCache cache) async =>
          (await cache.read(a, 0, 1000)).messages;

      test('starts with no state and no chats', () async {
        expect(await store.readState(), isNull);
        expect(await store.readChats(), isEmpty);
      });

      test('keeps the state applied, the latest one winning', () async {
        await store.apply(SyncApplication(state: state(3)));
        await store.apply(SyncApplication(state: state(7)));

        expect(await store.readState(), state(7));
      });

      test('reads the chats back in the chat list order', () async {
        await store.apply(
          SyncApplication(
            state: state(1),
            chats: [summary(a, topAt: 1), summary(b, topAt: 9)],
          ),
        );
        await store.apply(
          SyncApplication(state: state(2), chats: [summary(c, topAt: 5)]),
        );

        expect(
          [for (final chat in await store.readChats()) chat.chat],
          [b, c, a],
        );
      });

      test('an upsert replaces the chat\'s summary', () async {
        await store.apply(
          SyncApplication(state: state(1), chats: [summary(a, unread: 4)]),
        );
        await store.apply(
          SyncApplication(state: state(2), chats: [summary(a, unread: 1)]),
        );

        expect(await store.readChats(), [summary(a, unread: 1)]);
      });

      test(
        'keeps every field of a summary exactly, dates as instants',
        () async {
          final full = ChatSummary(
            chat: a,
            title: 'Ünï "quoted"\n\u{1F44D}',
            kind: ChatKind.channel,
            // Not what a channel carries; here only to round-trip it.
            peer: const UserId(77),
            avatarVersion: 42,
            topMessage: ChatTopMessage(
              id: 9,
              sender: 'sender "x"',
              date: DateTime.fromMicrosecondsSinceEpoch(1234567, isUtc: true),
              // A photo album: every thumb with what it is, its small
              // preview among it, so a row draws it before its chat opens.
              preview: MessagePreview(
                kind: MessagePreviewKind.photo,
                count: 2,
                text: MessagePreview.oneLine(
                  const RichText.plain('line\nbreak'),
                ),
                thumbs: [
                  MessagePreviewThumb.of(
                    ContentDescriptor(
                      key: const ContentKey.document('photo:1'),
                      mediaForm: MediaForm.still,
                      size: const ContentSize(1280, 853),
                      preview: ContentPreview.raster(
                        Uint8List.fromList(const [255, 216, 255, 224]),
                      ),
                    ),
                    spoiler: true,
                  ),
                  const MessagePreviewThumb(ContentKey.document('photo:2')),
                ],
              ),
              outgoing: true,
            ),
            unreadCount: 3,
            unreadMentions: 2,
            unreadReactions: 1,
            readInboxMaxId: 6,
            readOutboxMaxId: 8,
            markedUnread: true,
            pinnedRank: 0,
            folder: ChatFolder.archive,
            draft: ChatDraft(
              text: RichText('bold draft', const [
                Entity(0, 4, EntityKind.bold),
              ]),
              date: DateTime.fromMicrosecondsSinceEpoch(7654321),
            ),
            muted: true,
            // Not what a channel carries either; round-tripped.
            contact: true,
            bot: true,
            saved: true,
            rights: const EncodedChatRights('{"writes":false}'),
          );
          await store.apply(SyncApplication(state: state(1), chats: [full]));

          final [read] = await store.readChats();

          expect(read, full);
          expect(read.order, full.order);
        },
      );

      test('writes messages put and deleted to the message cache', () async {
        await store.apply(
          SyncApplication(
            state: state(1),
            puts: {
              a: [message(1), message(2), message(3)],
            },
          ),
        );
        await store.apply(
          SyncApplication(
            state: state(2),
            puts: {
              a: [message(4)],
            },
            deletes: const {
              a: {2},
            },
          ),
        );

        expect(await messageIds(a), [1, 3, 4]);
      });

      test('reactions change the rows held and nothing else', () async {
        MessageReactions liked(int count) => MessageReactions([
          ReactionCount(const Reaction.emoji('\u{1F44D}'), count: count),
        ]);
        await store.messages.write(a, 0, 63, [
          message(1),
          message(2).withReactions(liked(1)),
          message(3),
        ]);
        await store.messages.delete(a, [3]);
        await store.apply(
          SyncApplication(
            state: state(1),
            reactions: {
              a: {1: liked(2), 2: null, 3: liked(1), 4: liked(1)},
              b: {1: liked(1)},
            },
          ),
        );

        final span = await store.messages.read(a, 0, 63);
        expect(span.messages, [message(1).withReactions(liked(2)), message(2)]);
        expect(span.complete, isTrue);
        expect(await messageIds(b), isEmpty);
        expect(await store.readState(), state(1));
      });

      test('opened ids mark the rows held and nothing else', () async {
        await store.messages.write(a, 0, 63, [
          message(1),
          message(2),
          message(3),
        ]);
        await store.messages.delete(a, [3]);
        await store.apply(
          SyncApplication(
            state: state(1),
            opened: const {
              a: {1: null, 3: null, 4: null},
              b: {1: null},
            },
          ),
        );

        final span = await store.messages.read(a, 0, 63);
        expect(span.messages, [message(1).withContentOpened(), message(2)]);
        expect(span.complete, isTrue);
        expect(await messageIds(b), isEmpty);
        expect(await store.readState(), state(1));
      });

      test(
        'opened ids are marked with the rest, or not at all',
        () async {
          await store.apply(
            SyncApplication(
              state: state(1),
              puts: {
                a: [message(1)],
              },
            ),
          );
          await refuseWrites!(store);

          await expectLater(
            store.apply(
              SyncApplication(
                state: state(2),
                opened: const {
                  a: {1: null},
                },
              ),
            ),
            throwsA(anything),
          );

          expect(await contentOf(store.messages), [message(1)]);
        },
        skip: refuseWrites == null ? 'needs refuseWrites' : null,
      );

      test('marks opened ids alone, the state left where it is', () async {
        await store.apply(
          SyncApplication(
            state: state(1),
            puts: {
              a: [message(1), message(2), message(3)],
            },
            deletes: const {
              b: {1},
            },
          ),
        );
        await store.messages.delete(a, [3]);

        await store.markOpened(a, const {1, 3, 4});
        await store.markOpened(a, const {1});
        await store.markOpened(b, const {1});
        await store.markOpened(a, const {});

        expect(await contentOf(store.messages), [
          message(1).withContentOpened(),
          message(2),
        ]);
        expect(await messageIds(b), isEmpty);
        expect(await store.readState(), state(1));
      });

      test('an opened message keeps when, and the first time counts', () async {
        final first = DateTime.utc(2026, 1, 1, 12, 0, 0, 0, 7);
        final later = first.add(const Duration(minutes: 1));
        await store.apply(
          SyncApplication(
            state: state(1),
            puts: {
              a: [message(1), message(2), message(3)],
            },
          ),
        );

        await store.apply(
          SyncApplication(
            state: state(2),
            opened: {
              a: {1: first, 3: null},
            },
          ),
        );
        await store.markOpened(a, const {2}, at: first);
        // The server's word comes back later than the device's own.
        await store.apply(
          SyncApplication(
            state: state(3),
            opened: {
              a: {1: later, 2: later, 3: later},
            },
          ),
        );

        expect(await contentOf(store.messages), [
          message(1).withContentOpened(at: first),
          message(2).withContentOpened(at: first),
          message(3).withContentOpened(),
        ]);
        expect(
          [
            for (final read in await contentOf(store.messages))
              read.contentOpenedAt,
          ],
          [first, first, null],
        );
      });

      test('a removed chat loses its summary and its messages', () async {
        await store.apply(
          SyncApplication(
            state: state(1),
            puts: {
              a: [message(1)],
              b: [message(1)],
            },
            chats: [summary(a), summary(b)],
          ),
        );
        await store.apply(
          SyncApplication(state: state(2), removedChats: const {a}),
        );

        expect([for (final chat in await store.readChats()) chat.chat], [b]);
        expect(await messageIds(a), isEmpty);
        expect(await messageIds(b), [1]);
        expect(await store.readState(), state(2));
      });

      test('removing a chat it does not hold changes nothing else', () async {
        await store.apply(
          SyncApplication(state: state(1), chats: [summary(b)]),
        );
        await store.apply(
          SyncApplication(state: state(2), removedChats: const {a}),
        );

        expect(await store.readChats(), [summary(b)]);
      });

      ChatFilters filters() => ChatFilters([
        ChatFilter(
          id: const ChatFilterId(2),
          title: 'Ünï \u{1F44D}',
          kinds: ChatFilterKinds.contacts | ChatFilterKinds.bots,
          excludeMuted: true,
          excludeRead: true,
          excludeArchived: true,
          always: const [a],
          never: const [b],
          pinned: const [c, a],
        ),
        ChatFilter(id: const ChatFilterId(1), title: 'Second'),
      ]);

      test('starts with no filters', () async {
        expect(await store.readFilters(), ChatFilters.empty);
      });

      test('keeps the filters whole and in order', () async {
        await store.apply(SyncApplication(state: state(1), filters: filters()));

        expect(await store.readFilters(), filters());
      });

      test(
        'a write without filters keeps them; one with replaces them',
        () async {
          await store.apply(
            SyncApplication(state: state(1), filters: filters()),
          );
          await store.apply(
            SyncApplication(state: state(2), chats: [summary(a)]),
          );
          expect(await store.readFilters(), filters());

          final one = ChatFilters([filters().all.last]);
          await store.apply(SyncApplication(state: state(3), filters: one));
          expect(await store.readFilters(), one);

          await store.apply(
            SyncApplication(state: state(4), filters: ChatFilters.empty),
          );
          expect(await store.readFilters(), ChatFilters.empty);
        },
      );

      test('reset drops the state, the chats and the messages', () async {
        await store.apply(
          SyncApplication(
            state: state(1),
            puts: {
              a: [message(1)],
            },
            chats: [summary(a)],
            filters: filters(),
          ),
        );

        await store.reset();

        expect(await store.readState(), isNull);
        expect(await store.readChats(), isEmpty);
        expect(await store.readFilters(), ChatFilters.empty);
        expect(await messageIds(a), isEmpty);
        expect(await store.messages.readChats(), isEmpty);
      });

      test('works again after a reset', () async {
        await store.apply(SyncApplication(state: state(5)));
        await store.reset();
        await store.apply(
          SyncApplication(state: state(1), chats: [summary(a)]),
        );

        expect(await store.readState(), state(1));
        expect(await store.readChats(), [summary(a)]);
      });
    });
  }
}
