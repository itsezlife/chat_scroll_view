import 'package:chat_ui/src/reactions/reaction_picker_layout.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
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
    required this.width,
    this.assets,
    this.tabs = false,
    this.search = true,
    this.chosen = const {},
    this.away = const {},
    this.inStrip = const {},
    this.resultOf,
    this.tabScale,
  });

  /// What the reactions are drawn with.
  final ReactionSet set;

  /// The picker's words.
  final ReactionStrings words;

  /// Its measures.
  final ReactionPickerLayout layout;

  /// How wide the picker is.
  final double width;

  /// The host's content, for the tabs' covers. Null draws none.
  final ContentAssetScope? assets;

  /// Whether the packs have tabs.
  final bool tabs;

  /// Whether it has a search field.
  final bool search;

  /// The user's own reactions of the message.
  final Set<Reaction> chosen;

  /// The reactions whose picture is on its way to the message.
  final Set<Reaction> away;

  /// The reactions whose picture is between the strip and its cell among the
  /// first ones; the same reaction in a section further down is in its place.
  final Set<Reaction> inStrip;

  /// What choosing a reaction would do; one it denies is locked. Null locks
  /// none.
  final ReactionTapResult Function(Reaction reaction)? resultOf;

  /// How large the tabs' pictures are as the picker comes in; null for their
  /// own size.
  final ValueListenable<double>? tabScale;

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
        ReactionCollections.first || CollectionId$Query() => '',
        ReactionCollections.recent => words.recentlyUsed,
        ReactionCollections.popular => words.popular,
        _ => super.titleOf(collection, strings),
      };

  @override
  bool get headersCentered => layout.headersCentered;

  @override
  double? get headerFontSize => layout.headerFontSize;

  @override
  CatalogSearchTakeover get searchTakeover =>
      const CatalogSearchTakeover.atResults();

  // Said in the middle of the picker instead.
  @override
  String? emptyMessageOf(Collection collection, PanelStrings strings) =>
      switch (collection.id) {
        CollectionId$Query() => null,
        _ => super.emptyMessageOf(collection, strings),
      };

  @override
  Widget? buildNothingFound(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(
        child: ReactionPicture(
          reaction: _nothing,
          set: set,
          extent: _nothingExtent,
        ),
      ),
      const SizedBox(height: _nothingGap),
      Text(
        words.nothingFound,
        textAlign: TextAlign.center,
        style: ChromeTypography.of(context).copyWith(
          fontSize: _nothingText,
          color: ChromeThemeScope.panelOf(context).sectionTitle,
        ),
      ),
    ],
  );

  static const Reaction _nothing = Reaction.emoji('😖');
  static const double _nothingExtent = 36;
  static const double _nothingGap = 8;
  static const double _nothingText = 14;

  // --- The packs' tabs ------------------------------------------------------

  /// The tab of the reactions before the packs.
  static const EmojiCategoryTab reactionsTab = EmojiCategoryTab(
    id: 'reactions',
    icon: ChromeIconId('emoji.recents'),
    groupIds: ['reactions', 'reactions-recent', 'reactions-popular'],
    recents: true,
  );

  @override
  double get stripExtent => tabs ? layout.tabsExtent : 0;

  @override
  bool get stripSlidesAway => false;

  @override
  bool get stripKeepsHairline => true;

  @override
  Widget? buildStrip(BuildContext context, CatalogStripHandle strip) => tabs
      ? EmojiTabIconScope(
          child: EmojiCategoryStrip(
            handle: strip,
            assets: assets,
            tabs: const [reactionsTab],
            layout: EmojiStripLayout.grouped,
            inset: layout.tabsInset,
            pillRadius: layout.tabRadius,
            coverSize: layout.coverSize,
            tabScale: tabScale,
          ),
        )
      : null;

  @override
  SectionLayout layoutOf(
    Collection collection, {
    PanelArrangement arrangement = PanelArrangement.touch,
  }) => SectionLayout.grid(
    spanCount: layout.columnsIn(width),
    cellExtent: layout.rowIn(width),
    glyphExtent: layout.pictureSideIn(width),
    headerExtent: switch (collection.id) {
      ReactionCollections.first || CollectionId$Query() => 0,
      _ => layout.headerExtent,
    },
    insets: EdgeInsets.symmetric(horizontal: layout.sidePadding),
  );

  @override
  int? foldOf(Collection collection) =>
      switch ((collection.id, layout.packRows)) {
        (
          ReactionCollections.first ||
              ReactionCollections.recent ||
              ReactionCollections.popular ||
              CollectionId$Query(),
          _,
        ) ||
        (_, null) => null,
        (_, final rows?) => rows * layout.columnsIn(width),
      };

  @override
  CatalogLeaf leafOf(CollectionItem item, Collection collection) {
    final reaction = Reaction.ofKey(item.key);
    final mark = switch (reaction) {
      _
          when away.contains(reaction) ||
              (collection.id == ReactionCollections.first &&
                  inStrip.contains(reaction)) =>
        CatalogLeafMark.away,
      _ when denialOf(reaction) != null => CatalogLeafMark.locked,
      _ when chosen.contains(reaction) => CatalogLeafMark.chosen,
      _ => CatalogLeafMark.none,
    };
    return switch ((reaction, item.descriptor)) {
      (Reaction$Emoji(:final emoji), final descriptor) =>
        switch (ReactionPicture.playingContentOf(reaction, set)) {
          ContentKey$Unicode(:final sequence) => CatalogLeaf.unicode(
            sequence,
            spokenName: descriptor?.spokenName,
            mark: mark,
            tag: reaction,
          ),
          final key => CatalogLeaf(
            key: key,
            animated: true,
            spokenName: descriptor?.spokenName ?? emoji,
            mark: mark,
            tag: reaction,
          ),
        },
      (Reaction$Custom(), final descriptor?) => CatalogLeaf.fromDescriptor(
        descriptor,
        mark: mark,
        tag: reaction,
      ),
      // Nothing describes it, a recent one say: it plays where it can.
      (Reaction$Custom(:final key), null) => CatalogLeaf(
        key: key,
        semanticKind: SemanticKind.customEmoji,
        animated: true,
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
