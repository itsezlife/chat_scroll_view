/// Names a reaction chip for assistive technology.
typedef ReactionChipLabel =
    String Function(String? reaction, int count, {required bool mine});

/// Strings spoken or announced by assistive technology: panel state changes,
/// search result counts and action labels with no visible text.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation. Plural and data-dependent wording are functions so a host can
/// apply its language's rules.
final class SemanticsStrings {
  /// Semantics strings with every member given.
  const SemanticsStrings({
    required this.panelOpened,
    required this.panelClosed,
    required this.pageSelected,
    required this.searchFieldLabel,
    required this.searchResultCount,
    required this.backspaceAction,
    required this.variantsAction,
    required this.categoryStripLabel,
    required this.stickerPackStripLabel,
    required this.reactionChip,
  });

  /// Announced when the panel opens.
  final String panelOpened;

  /// Announced when the panel closes.
  final String panelClosed;

  /// Announced when the page named [pageLabel] (already a display name, not a
  /// page id) becomes the selected one.
  final String Function(String pageLabel) pageSelected;

  /// Semantic label of the search field.
  final String searchFieldLabel;

  /// Announced when a search settles on [count] results; `0` means none.
  /// Plural rules are the host language's.
  final String Function(int count) searchResultCount;

  /// Semantic label of the backspace action.
  final String backspaceAction;

  /// Label of the custom action that opens an item's variants (skin tones).
  final String variantsAction;

  /// Semantic label of the strip that jumps between categories.
  final String categoryStripLabel;

  /// Semantic label of the strip that jumps between sticker packs.
  final String stickerPackStripLabel;

  /// Label of a reaction chip under a message: [reaction] is its emoji, or
  /// null for a custom emoji (which has no name), [count] how many users
  /// chose it, [mine] whether the user is one of them.
  final ReactionChipLabel reactionChip;
}
