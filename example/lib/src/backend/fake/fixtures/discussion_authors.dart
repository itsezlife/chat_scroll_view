import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:content_model/content_model.dart' show UserId;

/// The authors of the bundled discussion, as the account sees them.
///
/// The bundled comments name their authors and no user. Which user each of
/// them is, is said here as the discussion is imported, so a row's sender id
/// is the whole answer from there on.
abstract final class DiscussionAuthors {
  /// Whether what [author] wrote is the demo user's own, which gives the
  /// discussion two sides.
  static bool isDemoUser(String author) => _demoUser.contains(author);

  /// The user each of [authors] is, by name: [self] for the ones the account's
  /// user stands for, a user of their own for any other.
  static Map<String, UserId> idsOf(
    List<String> authors, {
    required UserId self,
  }) => {
    for (final (index, author) in authors.indexed)
      author: isDemoUser(author) ? self : UserId(_firstId + index),
  };

  /// The names the account's user [self] stands for: what a message stored
  /// without its sender's id was theirs by.
  static Map<String, UserId> namesOf(UserId self) => {
    for (final name in _demoUser) name: self,
  };

  // Past the people of the chats, who have the first ids.
  static const int _firstId = SeedPerson.firstId + 10000;

  static const Set<String> _demoUser = {
    'Hixie',
    'justinmc',
    'jonahwilliams',
    'chunhtai',
    'tvolkert',
    'goderbauer',
    'zanderso',
    'liyuqian',
    'aam',
    'gspencergoog',
    'mit-mit',
    'xster',
    'AlexV525',
    'maheshj01',
    'darshankawar',
    'gaaclarke',
    'knopp',
    'mraleph',
    'jmagman',
    'danagbemava-nc',
    'huycozy',
    'slightfoot',
    'guidezpl',
    'pedromassango',
    'abarth',
    'gnprice',
    'cbracken',
    'exaby73',
    'loic-sharma',
    'nt4f04uNd',
    'jason-simmons',
    'ColdPaleLight',
  };
}
