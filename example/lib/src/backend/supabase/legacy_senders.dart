/// The authors of the discussion the Supabase project is seeded with
/// (`example/supabase`), as its rows name them.
///
/// The discussion was imported by its authors' names: each row carries one as
/// its `legacy_sender` and is filed under the one user the import ran as.
/// Which of those authors that user stands for is data of the import, not of
/// a chat's rows: a project without imported messages never reads it.
abstract final class LegacySenders {
  /// Whether what [author] wrote is the importing user's own, which gives the
  /// discussion two sides.
  static bool areTheImporter(String author) => _importer.contains(author);

  static const Set<String> _importer = {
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
