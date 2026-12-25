/// The authors of the bundled discussion, as the account sees them.
///
/// The bundled comments name their authors and no user. Which of them the
/// account's user stands for is said here, so a row's sender id is the whole
/// answer from there on.
abstract final class DiscussionAuthors {
  /// Whether what [author] wrote is the demo user's own, which gives the
  /// discussion two sides.
  static bool isDemoUser(String author) => _demoUser.contains(author);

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
