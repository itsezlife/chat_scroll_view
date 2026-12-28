import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  const chat = CachedChatId('chat');

  ReactionSetContract.run(
    () => ReactionSetHarness(
      set: FakeReactionSet(
        [like, heart],
        content: {
          (like, ReactionRole.still): const ContentKey.document('like-still'),
          (like, ReactionRole.around): const ContentKey.document('like-around'),
        },
      ),
      outside: fire,
      custom: cat,
    ),
  );

  ReactorsSourceContract.run(() {
    final reactors = [
      for (var i = 0; i < 5; i++)
        by(UserId(i + 1), i.isEven ? like : heart, minute: 9 - i),
    ];
    return ReactorsSourceHarness(
      source: FakeReactorsSource({(chat, 7): reactors}),
      chat: chat,
      message: 7,
      reactors: reactors,
      unreadable: 8,
    );
  });

  UnreadReactionsSourceContract.run(
    () => UnreadReactionsSourceHarness(
      source: FakeUnreadReactionsSource({
        chat: {30, 12, 21},
      }),
      chat: chat,
      oldest: 12,
      readChat: const CachedChatId('read'),
    ),
  );

  group('the fakes fail on demand', () {
    test('reactors', () async {
      final source = FakeReactorsSource({})..unreachable = true;
      await expectLater(
        source.page(chat, 7, limit: 10),
        throwsA(isA<ReactionsUnreachable>()),
      );
      expect(source.requests, hasLength(1));
    });

    test('unread reactions', () async {
      final source = FakeUnreadReactionsSource({})..unreachable = true;
      await expectLater(
        source.oldest(chat),
        throwsA(isA<ReactionsUnreachable>()),
      );
      expect(source.requests, [chat]);
    });
  });
}
