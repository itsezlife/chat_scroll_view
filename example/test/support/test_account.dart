import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/account_session.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/seed_histories.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:content_model/content_model.dart' show UserId;

/// The account the tests' in-process servers start with.
abstract final class TestAccount {
  /// Its user.
  static const SelfUser me = SelfUser(UserId(1), 'Hixie');

  /// The account with no chats: a server's chats are then the ones a test
  /// opens.
  static const AccountSeed seed = AccountSeed(self: me);

  /// Its session.
  static const AccountSession$Fake session = AccountSession$Fake(
    account: 'demo',
    user: me,
  );

  /// Someone other than its user.
  static const SeedPerson alice = SeedPerson(
    UserId(SeedPerson.firstId),
    'Alice',
  );

  /// The account with [chats], each starting with [shipped] messages, the
  /// last of them [newest]'s where it names one, or as [histories] says.
  static AccountSeed of(
    List<SeedChat> chats, {
    List<SeedPerson> people = const [],
    int shipped = 0,
    Map<ChatId, IChatMessage> newest = const {},
    SeedHistories? histories,
  }) => AccountSeed(
    self: me,
    people: people,
    chats: chats,
    histories:
        histories ??
        TestHistories((chat) => TestChatSeed(shipped, newest: newest[chat])),
  );
}

/// The histories a test gives, by chat.
final class TestHistories implements SeedHistories {
  /// The history [_of] each chat.
  const TestHistories(this._of);

  /// [seed] in every chat.
  TestHistories.all(ChatSeed seed) : _of = ((_) => seed);

  final ChatSeed Function(ChatId chatId) _of;

  @override
  Future<ChatSeed> of(ChatId chatId, {required DateTime at}) async =>
      _of(chatId);

  @override
  Future<ChatSeed> listedOf(ChatId chatId, {required DateTime at}) =>
      of(chatId, at: at);
}

/// A history told by its [count] and its [newest] message alone: a read of it
/// finds that message.
final class TestChatSeed implements ChatSeed {
  /// [count] messages, the last of them [newest].
  const TestChatSeed(this.count, {this.newest});

  @override
  final int count;

  @override
  final IChatMessage? newest;

  @override
  Future<List<IChatMessage>> read(
    int fromId,
    int toId, {
    bool inPlace = false,
  }) async => [
    if (newest case final newest?)
      if (newest.id >= fromId && newest.id <= toId) newest,
  ];
}
