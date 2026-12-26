import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:content_model/content_model.dart' show UserId;

/// The people of the bundled chats. Their ids are kept on devices (who
/// reacted, whom a chat is with), so they never change.
abstract final class BundledPeople {
  /// Of a direct chat, a contact.
  static const SeedPerson ada = SeedPerson(
    UserId(SeedPerson.firstId + 1),
    'Ada',
  );

  /// Of a direct chat.
  static const SeedPerson grace = SeedPerson(
    UserId(SeedPerson.firstId + 6),
    'Grace',
  );

  /// Of a direct chat, a bot.
  static const SeedPerson helperBot = SeedPerson(
    UserId(SeedPerson.firstId + 8),
    'Helper Bot',
  );

  /// Of a direct chat in the archive.
  static const SeedPerson linus = SeedPerson(
    UserId(SeedPerson.firstId + 11),
    'Linus',
  );

  /// The members who act in every group, in order.
  static const List<SeedPerson> members = [
    SeedPerson(UserId(SeedPerson.firstId + 500), 'Anna'),
    SeedPerson(UserId(SeedPerson.firstId + 501), 'Boris'),
    SeedPerson(UserId(SeedPerson.firstId + 502), 'Clara'),
  ];

  /// Known to the server and in none of the chats: whom a message of a group
  /// may mention beside its members.
  static const List<SeedPerson> others = [
    alice,
    SeedPerson(
      UserId(SeedPerson.firstId + 601),
      'Alan Turing',
      username: 'alan',
    ),
    dana,
    SeedPerson(
      UserId(SeedPerson.firstId + 603),
      'Boris Ivanov',
      username: 'boris',
    ),
  ];

  /// Of [others], one with a username.
  static const SeedPerson alice = SeedPerson(
    UserId(SeedPerson.firstId + 600),
    'Alice Smith',
    username: 'alice',
  );

  /// Of [others], one with none.
  static const SeedPerson dana = SeedPerson(
    UserId(SeedPerson.firstId + 602),
    'Dana Lee',
  );

  /// Everyone.
  static const List<SeedPerson> all = [
    ada,
    grace,
    helperBot,
    linus,
    ...members,
    ...others,
  ];
}
