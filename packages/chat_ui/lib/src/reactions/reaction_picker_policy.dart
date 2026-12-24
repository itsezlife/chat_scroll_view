import 'package:chat_ui/src/reactions/reaction_picker_layout.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' show EdgeInsets;
import 'package:panel_catalog/panel_catalog.dart';
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_shell/panel_shell.dart';

/// The panels' catalogue page as the full reaction picker: what its sections
/// are called, how its cells are laid out and which of them are marked.
final class ReactionPickerPolicy extends CatalogPagePolicy {
  /// The page over the reactions of [set].
  const ReactionPickerPolicy({
    required this.set,
    required this.words,
    required this.layout,
    required this.columns,
    this.search = true,
    this.chosen = const {},
    this.away = const {},
    this.resultOf,
  });

  /// What the reactions are drawn with.
  final ReactionSet set;

  /// The picker's words.
  final ReactionStrings words;

  /// Its measures.
  final ReactionPickerLayout layout;

  /// How many cells a row has.
  final int columns;

  /// Whether it has a search field.
  final bool search;

  /// The user's own reactions of the message.
  final Set<Reaction> chosen;

  /// The reactions whose picture is elsewhere: in the strip it grows from, or
  /// on its way to the message.
  final Set<Reaction> away;

  /// What choosing a reaction would do; one it denies is locked. Null locks
  /// none.
  final ReactionTapResult Function(Reaction reaction)? resultOf;

  /// Why [reaction] may not be chosen; null when it may.
  ReactionDenial? denialOf(Reaction reaction) => switch (resultOf?.call(
    reaction,
  )) {
    ReactionTapResult$Denied(:final denial) => denial,
    ReactionTapResult$Set() || ReactionTapResult$Unchanged() || null => null,
  };

  @override
  PageCapabilities get capabilities => capabilitiesOf(search: search);

  /// What the page of a picker with a [search] field, or without, declares.
  static PageCapabilities capabilitiesOf({required bool search}) => search
      ? const PageCapabilities(
          search: true,
          searchPlacement: SearchPlacement.inline,
        )
      : PageCapabilities.none;

  @override
  String titleOf(Collection collection, PanelStrings strings) =>
      switch (collection.id) {
        ReactionCollections.first => '',
        ReactionCollections.recent => words.recentlyUsed,
        ReactionCollections.popular => words.popular,
        _ => super.titleOf(collection, strings),
      };

  @override
  String? emptyMessageOf(Collection collection, PanelStrings strings) =>
      switch (collection.id) {
        CollectionId$Query() => words.nothingFound,
        _ => super.emptyMessageOf(collection, strings),
      };

  @override
  SectionLayout layoutOf(
    Collection collection, {
    PanelArrangement arrangement = PanelArrangement.touch,
  }) => SectionLayout.grid(
    spanCount: columns,
    cellExtent: layout.row,
    glyphExtent: layout.strip.picture,
    headerExtent: switch (collection.id) {
      ReactionCollections.first || CollectionId$Query() => 0,
      _ => ReactionPickerLayout.headerExtent,
    },
    insets: EdgeInsets.symmetric(horizontal: layout.sidePadding),
  );

  @override
  CatalogLeaf leafOf(CollectionItem item, Collection collection) {
    final reaction = Reaction.ofKey(item.key);
    final mark = switch (reaction) {
      _ when away.contains(reaction) => CatalogLeafMark.away,
      _ when denialOf(reaction) != null => CatalogLeafMark.locked,
      _ when chosen.contains(reaction) => CatalogLeafMark.chosen,
      _ => CatalogLeafMark.none,
    };
    return switch ((item.descriptor, reaction)) {
      (final descriptor?, _) => CatalogLeaf.fromDescriptor(
        descriptor,
        mark: mark,
        tag: reaction,
      ),
      (null, Reaction$Emoji(:final emoji)) => switch (ReactionPicture.contentOf(
        reaction,
        set,
      )) {
        ContentKey$Unicode(:final sequence) => CatalogLeaf.unicode(
          sequence,
          mark: mark,
          tag: reaction,
        ),
        final key => CatalogLeaf(
          key: key,
          spokenName: emoji,
          mark: mark,
          tag: reaction,
        ),
      },
      (null, Reaction$Custom(:final key)) => CatalogLeaf(
        key: key,
        mark: mark,
        tag: reaction,
      ),
    };
  }

  @override
  CatalogPick? pickOf(
    CatalogLeafHit hit,
    Collection collection, {
    required bool searching,
  }) => switch (hit.leaf.tag) {
    final Reaction reaction => CatalogPick(
      key: reaction.key,
      kind: hit.leaf.semanticKind,
      recentsKind: SemanticKind.reaction,
      source: searching ? PickSource.search : PickSource.collection,
    ),
    _ => null,
  };
}
