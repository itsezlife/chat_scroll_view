/// Strings of the full player: its list, its search and what can be done with a
/// track. The names of its controls are `PlayerControlStrings`.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class FullPlayerStrings {
  /// Full player strings with every member given.
  const FullPlayerStrings({
    required this.title,
    required this.back,
    required this.search,
    required this.searchHint,
    required this.clearSearch,
    required this.nothingFound,
    required this.listFailed,
    required this.retryList,
    required this.more,
    required this.forward,
    required this.share,
    required this.save,
    required this.showInChat,
    required this.cast,
    required this.showCover,
    required this.closeCover,
    required this.nothingFoundFor,
    required this.castingTo,
  });

  /// Over the list, where the host names no other.
  final String title;

  /// Leaves the player.
  final String back;

  /// Opens the search.
  final String search;

  /// In the empty search field.
  final String searchHint;

  /// Empties the search field.
  final String clearSearch;

  /// Nothing matches the search.
  final String nothingFound;

  /// A part of the list could not load.
  final String listFailed;

  /// Loads that part again.
  final String retryList;

  /// Opens what can be done with a track.
  final String more;

  /// Sends a track on.
  final String forward;

  /// Gives its file to another app.
  final String share;

  /// Keeps its file.
  final String save;

  /// Goes to its message.
  final String showInChat;

  /// Chooses another device.
  final String cast;

  /// Shows its cover large.
  final String showCover;

  /// Closes the large cover.
  final String closeCover;

  /// Below [nothingFound], with what was searched for.
  final String Function(String query) nothingFoundFor;

  /// [cast] while a track sounds on a device, by its name.
  final String Function(String device) castingTo;
}
