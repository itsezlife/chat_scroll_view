import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const a = CachedChatId('a');
  const b = CachedChatId('b');
  final state = SyncState(pts: 1, date: DateTime.utc(2026));

  CachedMessage message(int id) => CachedMessage(
    id: id,
    sender: 's',
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
    body: 'b',
  );

  ChatSummary summary(CachedChatId chat) => ChatSummary(chat: chat, title: 't');

  group('SyncApplication', () {
    test('rejects a write that contradicts itself', () {
      // Rows: what is wrong, and the application that does it.
      final table = <(String, SyncApplication Function())>[
        (
          'a message put and deleted',
          () => SyncApplication(
            state: state,
            puts: {
              a: [message(1)],
            },
            deletes: const {
              a: {1},
            },
          ),
        ),
        (
          'a message put twice',
          () => SyncApplication(
            state: state,
            puts: {
              a: [message(1), message(1)],
            },
          ),
        ),
        (
          'a chat upserted twice',
          () => SyncApplication(state: state, chats: [summary(a), summary(a)]),
        ),
        (
          'a chat upserted and removed',
          () => SyncApplication(
            state: state,
            chats: [summary(a)],
            removedChats: const {a},
          ),
        ),
        (
          'a chat removed with messages put',
          () => SyncApplication(
            state: state,
            puts: {
              a: [message(1)],
            },
            removedChats: const {a},
          ),
        ),
        (
          'a chat removed with messages deleted',
          () => SyncApplication(
            state: state,
            deletes: const {
              a: {1},
            },
            removedChats: const {a},
          ),
        ),
        (
          'reactions of a message put',
          () => SyncApplication(
            state: state,
            puts: {
              a: [message(1)],
            },
            reactions: const {
              a: {1: null},
            },
          ),
        ),
        (
          'reactions of a message deleted',
          () => SyncApplication(
            state: state,
            deletes: const {
              a: {1},
            },
            reactions: const {
              a: {1: null},
            },
          ),
        ),
        (
          'a chat removed with reactions',
          () => SyncApplication(
            state: state,
            reactions: const {
              a: {1: null},
            },
            removedChats: const {a},
          ),
        ),
        (
          'an opened message put',
          () => SyncApplication(
            state: state,
            puts: {
              a: [message(1)],
            },
            opened: const {
              a: {1: null},
            },
          ),
        ),
        (
          'an opened message deleted',
          () => SyncApplication(
            state: state,
            deletes: const {
              a: {1},
            },
            opened: const {
              a: {1: null},
            },
          ),
        ),
        (
          'a chat removed with messages opened',
          () => SyncApplication(
            state: state,
            opened: const {
              a: {1: null},
            },
            removedChats: const {a},
          ),
        ),
      ];

      for (final (wrong, make) in table) {
        expect(make, throwsArgumentError, reason: wrong);
      }
    });

    test('allows the same id put in one chat and deleted in another', () {
      final application = SyncApplication(
        state: state,
        puts: {
          a: [message(1)],
        },
        deletes: const {
          b: {1},
        },
      );

      expect(application.puts[a], [message(1)]);
      expect(application.deletes[b], {1});
    });

    test('drops empty entries and copies what it is given', () {
      final puts = {
        a: [message(1)],
        b: <CachedMessage>[],
      };

      final application = SyncApplication(state: state, puts: puts);
      puts[a]!.add(message(2));

      expect(application.puts.keys, [a]);
      expect(application.puts[a], [message(1)]);
      expect(
        () => application.puts[a]!.add(message(3)),
        throwsUnsupportedError,
      );
      expect(() => application.chats.add(summary(a)), throwsUnsupportedError);
    });
  });

  group('SyncUpdate and Difference', () {
    test('are values', () {
      expect(
        const SyncUpdate.deleteMessages(a, [1, 2]),
        const SyncUpdate.deleteMessages(a, [1, 2]),
      );
      expect(
        const SyncUpdate.pinnedOrder([a, b]),
        isNot(const SyncUpdate.pinnedOrder([b, a])),
      );
      expect(
        SyncUpdate.newMessage(
          a,
          message(1),
          preview: MessagePreview.text('p'),
          outgoing: true,
        ),
        SyncUpdate.newMessage(
          a,
          message(1),
          preview: MessagePreview.text('p'),
          outgoing: true,
        ),
      );
      expect(
        const SyncUpdate.contentOpened(a, [1, 2]),
        const SyncUpdate.contentOpened(a, [1, 2]),
      );
      expect(
        const SyncUpdate.contentOpened(a, [1]),
        isNot(const SyncUpdate.contentOpened(a, [2])),
      );
      MessageReactions liked(int count) => MessageReactions([
        ReactionCount(const Reaction.emoji('👍'), count: count),
      ]);
      expect(
        SyncUpdate.messageReactions(a, 1, liked(1)),
        SyncUpdate.messageReactions(a, 1, liked(1)),
      );
      expect(
        SyncUpdate.messageReactions(a, 1, liked(1)),
        isNot(const SyncUpdate.messageReactions(a, 1, null)),
      );
      expect(
        Difference.complete(const [SyncUpdate.unknown('x')], state),
        Difference.complete(const [SyncUpdate.unknown('x')], state),
      );
      expect(Difference.empty(state), isNot(Difference.tooLong(state)));
    });

    test('a new message is its chat list top message', () {
      final update = SyncUpdate$NewMessage(
        a,
        message(7),
        preview: MessagePreview.text('hello'),
        outgoing: true,
      );

      expect(
        update.top,
        ChatTopMessage(
          id: 7,
          sender: 's',
          date: DateTime.utc(2026),
          preview: MessagePreview.text('hello'),
          outgoing: true,
        ),
      );
    });

    test('keep user content out of their text forms', () {
      final update = SyncUpdate.newMessage(
        a,
        message(1),
        preview: MessagePreview.text('secret'),
      );

      expect(update.toString(), isNot(contains('secret')));
    });
  });
}
