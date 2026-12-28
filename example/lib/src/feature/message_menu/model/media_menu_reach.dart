/// Which media a message menu opened beside a message's media (on its
/// caption, its padding, beside the bubble) reaches; a press on an item
/// always reaches that item.
enum MediaMenuReach {
  /// The whole message: one item alone, or every item of an album, each
  /// row acting on all of them (Android).
  wholeMessage,

  /// The first item (iOS).
  firstItem,

  /// None: media rows only over an item (desktop).
  pressedItemOnly,
}
