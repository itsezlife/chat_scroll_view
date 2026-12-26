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

  /// Everyone.
  static const List<SeedPerson> all = [
    ada,
    grace,
    helperBot,
    linus,
    ...members,
  ];
}
