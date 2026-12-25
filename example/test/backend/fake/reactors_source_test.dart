/// Who reacted and the oldest unread reaction, read from the in-process
/// server.
///
/// **Seam:** `AccountReactions$Fake`, under the package's contracts.
library;

import 'package:chat_scroll_view_example/src/backend/fake/account_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_account.dart';

const _thumb = Reaction.emoji('👍');
const _heart = Reaction.emoji('❤️');

const _chat = ChatId('c');

void main() {
  group('reactors', () {
    ReactorsSourceContract.run(() {
      final server = ChatServer$Fake(seed: TestAccount.seed)
        ..open(_chat, nextId: 3);
      for (final (user, reaction) in [(1, _thumb), (2, _heart), (3, _thumb)]) {
        server.react(_chat, 1, user: UserId(user), reactions: [reaction]);
      }
      return ReactorsSourceHarness(
        source: AccountReactions$Fake(server).reactors,
        chat: _chat,
        message: 1,
        reactors: server.reactorsOf(_chat, 1),
        unreadable: 2,
      );
    });
  });

  group('unread', () {
    UnreadReactionsSourceContract.run(() async {
      const read = ChatId('read');
      final server = ChatServer$Fake(seed: TestAccount.seed)
        ..open(_chat, nextId: 9)
        ..open(read, nextId: 9);
      for (final message in [7, 8]) {
        server.react(
          _chat,
          message,
          user: const UserId(2),
          reactions: const [_heart],
          unread: true,
        );
      }
      return UnreadReactionsSourceHarness(
        source: AccountReactions$Fake(server).unread,
        chat: _chat,
        oldest: 7,
        readChat: read,
      );
    });
  });
}
