/// What the buttons of the chat's header do.
abstract interface class ChatHeaderCommands {
  /// The header's back, in every mode: ends the selection or the search it
  /// shows, or leaves the chat; completes with whether it left.
  Future<bool> back();

  /// Opens the search in the chat.
  void openSearch();

  /// The more-options menu opened ([open]), or has gone.
  void onMenu({required bool open});
}
