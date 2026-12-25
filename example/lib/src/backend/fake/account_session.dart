import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/discussion_authors.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show BundledMessages;
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:content_model/content_model.dart' show UserId;

/// The in-process server's one user ([me]), signed in from the start.
final class AccountSession$Fake implements AccountSession {
  /// The user's session, on a server whose chats start with [messages].
  const AccountSession$Fake({
    this.messages = BundledMessages.commentsWithShowcase,
  });

  /// What the server's chats start with.
  final BundledMessages messages;

  /// The user the server's account is: no one else on it shares the id.
  static const SelfUser me = SelfUser(UserId(1), 'Hixie');

  /// Who a message by [author] is from. The server keeps names alone: the
  /// ones the user writes under are [me], every other author is nobody
  /// known.
  static UserId? idOf(String author) =>
      author == me.name || DiscussionAuthors.isDemoUser(author) ? me.id : null;

  /// One per [messages]: the same chat id is another conversation in each, so
  /// the device's copy of one is not another's.
  @override
  String get account => switch (messages) {
    BundledMessages.commentsWithShowcase => 'demo',
    final messages => 'demo.${messages.name}',
  };

  @override
  SelfUser get user => me;

  @override
  Future<SelfUser?> storedUser() async => null;

  @override
  Future<SelfUser> signIn() async => me;
}
