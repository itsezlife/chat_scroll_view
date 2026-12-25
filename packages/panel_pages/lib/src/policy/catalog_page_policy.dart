import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:panel_catalog/panel_catalog.dart';
import 'package:panel_pages/src/page/catalog_strip.dart';
import 'package:panel_pages/src/policy/catalog_search_takeover.dart';
import 'package:panel_pages/src/theme/chrome_catalog_theme.dart';
import 'package:panel_shell/panel_shell.dart';

/// What a page reports when the user picks a cell.
@immutable
final class CatalogPick {
  /// A pick of [key], content of [kind], made from [source] and filed under
  /// the recents of [recentsKind] ([kind] when omitted).
  const CatalogPick({
    required this.key,
    required this.kind,
    required this.source,
    SemanticKind? recentsKind,
  }) : recentsKind = recentsKind ?? kind;

  /// Identity of the picked content.
  final ContentKey key;

  /// What the content is: the cell's own kind.
  final SemanticKind kind;

  /// The recents list the pick is filed under: [kind], unless the page keeps
  /// one list for several kinds (`ContentPicked.recentsKind`).
  final SemanticKind recentsKind;

  /// Where in the page the pick was made.
  final PickSource source;

  @override
  bool operator ==(Object other) =>
      other is CatalogPick &&
      other.key == key &&
      other.kind == kind &&
      other.recentsKind == recentsKind &&
      other.source == source;

  @override
  int get hashCode => Object.hash(key, kind, recentsKind, source);

  @override
  String toString() => 'CatalogPick($key, $kind, $recentsKind, $source)';
}

/// One entry of a context menu a policy offers for a cell.
///
/// Declarative on purpose: the policy says what the menu holds and, when an
/// item is chosen, is asked what it does ([CatalogPagePolicy.onMenuAction]);
/// the page draws the menu and owns its focus, keys and hold on auto-hide.
@immutable
sealed class CatalogMenuEntry {
  const CatalogMenuEntry();

  /// An item the user can choose; see [CatalogMenuItem].
  const factory CatalogMenuEntry.item({
    required String id,
    required String label,
    bool attention,
    ChromeIconId? icon,
  }) = CatalogMenuItem;

  /// A line between two groups of items; see [CatalogMenuSeparator].
  const factory CatalogMenuEntry.separator() = CatalogMenuSeparator;
}

/// A choosable item of a context menu.
final class CatalogMenuItem extends CatalogMenuEntry {
  /// An item [label]led, answered by [id] when chosen.
  const CatalogMenuItem({
    required this.id,
    required this.label,
    this.attention = false,
    this.icon,
  });

  /// Names the item to [CatalogPagePolicy.onMenuAction]; unique in its menu.
  final String id;

  /// The text of the item, in the language of the panel strings.
  final String label;

  /// Whether the item is drawn in the attention colour: one that throws
  /// something away.
  final bool attention;

  /// The icon the item leads with, or null for a label alone.
  final ChromeIconId? icon;

  @override
  bool operator ==(Object other) =>
      other is CatalogMenuItem &&
      other.id == id &&
      other.label == label &&
      other.attention == attention &&
      other.icon == icon;

  @override
  int get hashCode => Object.hash(id, label, attention, icon);

  @override
  String toString() => 'CatalogMenuItem($id, $label)';
}

/// A separator line between two groups of items.
final class CatalogMenuSeparator extends CatalogMenuEntry {
  /// A separator.
  const CatalogMenuSeparator();

  @override
  bool operator ==(Object other) => other is CatalogMenuSeparator;

  @override
  int get hashCode => (CatalogMenuSeparator).hashCode;

  @override
  String toString() => 'CatalogMenuSeparator()';
}

/// One long press in progress, handed out by the policy at its start.
///
/// The page forwards the rest of the gesture to it and ends it when the
/// gesture does, or when the page goes away first. What a long press shows (a
/// variant picker, a sticker preview) is the session's business; the page only
/// carries the gesture to it.
///
/// A session may outlive the gesture: one that stays up after the button is
/// released (a picker that waits for the next click) keeps [isOpen] true until
/// it closes itself. The page keeps the cell the session belongs to pinned
/// (hover wash held, wheel locked) for as long as it is open.
abstract interface class CatalogLongPressSession {
  /// Whether the session still shows something; false once it is over, by a
  /// choice, a dismissal or [cancel].
  ValueListenable<bool> get isOpen;

  /// The finger moved.
  void update(LongPressMoveUpdateDetails details);

  /// The finger lifted. The session is over.
  void end(LongPressEndDetails details);

  /// The gesture was interrupted: the page left the tree, its snapshot dropped
  /// the cell, or another long press began. The session is over.
  void cancel();
}

/// What makes one kind of content (emoji, stickers, GIFs) a page: the
/// decisions a [CatalogPage] does not make for it.
///
/// A page scaffold turns [Collection]s into a catalogue, loads them as they
/// come near, searches, reports and forwards; a policy answers the questions
/// whose answer depends on the kind of content. Every method has a default
/// that suits a plain grid of described content, so a kind overrides only what
/// differs, and a page is a thin composition of a source and a policy.
///
/// Methods are pure functions of their arguments: the scaffold calls them
/// whenever it rebuilds the catalogue and may call them in any order and
/// repeatedly. A policy keeps no state a call depends on. `strings` are the
/// panel strings of the host's language at the time of the call.
///
/// ## Section identity
///
/// Each collection becomes one section whose id is [sectionIdOf]. The id is
/// the first half of a cell's identity (`CatalogLeafHit.sectionId`), so it
/// stays the same for the same collection across rebuilds.
abstract class CatalogPagePolicy {
  /// A policy with every default.
  const CatalogPagePolicy();

  // --- What the page declares -----------------------------------------------

  /// What the page declares to the shell: whether it maps the search query, has
  /// a top strip, and which bottom-bar actions it offers.
  ///
  /// Read when the page is registered (`PanelPage.capabilities`), before any
  /// widget exists.
  PageCapabilities get capabilities => PageCapabilities.none;

  // --- From collections to sections -----------------------------------------

  /// The collections shown while browsing, from everything [all] the source
  /// publishes, in display order.
  ///
  /// Asked the same way whether search is open or not: an open search with no
  /// query keeps the catalogue on screen, so the
  /// policy has no say in it. The default shows everything.
  List<Collection> visibleCollections(List<Collection> all) => all;

  /// The id of the section that shows [collection].
  ///
  /// The default is the collection id's own text, which is unique within a
  /// source.
  String sectionIdOf(Collection collection) => collection.id.toString();

  /// The title painted in the section header.
  ///
  /// The default is the collection's own title, the panel strings' title for
  /// recents and for search results, and empty otherwise.
  String titleOf(Collection collection, PanelStrings strings) =>
      switch (collection.id) {
        CollectionId$Query() => strings.searchResultsTitle,
        CollectionId$WellKnown(:final list) when list == WellKnownList.recent =>
          strings.recentlyUsedTitle,
        _ => collection.metadata.title ?? '',
      };

  /// How far in from the start edge the titles of section headers begin, or
  /// null for the viewport's default. A list sets it per kind of
  /// content (the sticker list's titles sit 15 in, the emoji list's 5).
  double? get headerStartInset => null;

  /// Whether the titles of section headers sit in the middle of their bands.
  bool get headersCentered => false;

  /// The size of section titles, or null for the viewport's default.
  double? get headerFontSize => null;

  /// How the cells answer the mouse, a press and a preview: an emoji's by
  /// default. A list of another kind of content says so (the sticker list's
  /// hover box is the whole cell, and a touch press on it draws nothing).
  CatalogCellFeedback get cellFeedback => CatalogCellFeedback.emoji;

  /// The geometry of the section under [arrangement], or null for the
  /// viewport's defaults.
  SectionLayout? layoutOf(
    Collection collection, {
    PanelArrangement arrangement = PanelArrangement.touch,
  }) => null;

  /// How many cells the section shows until the user opens it, the last of
  /// them saying how many more there are; null shows them all, the default.
  int? foldOf(Collection collection) => null;

  /// The box the section's content is drawn in, or null for what each cell's
  /// facts say.
  CatalogContentBox? contentBoxOf(Collection collection) => null;

  /// The stand-in of the section's cells, or null for what each cell's facts
  /// say.
  CatalogPlaceholderStyle? placeholderStyleOf(Collection collection) => null;

  /// How many skeleton cells the section paints while its collection loads or
  /// failed to, or null for one row.
  int? skeletonCountOf(Collection collection) => null;

  /// The message painted when the collection is loaded and empty, or null for
  /// the header alone.
  ///
  /// The default is the panel strings' text for empty search results.
  String? emptyMessageOf(Collection collection, PanelStrings strings) =>
      switch (collection.id) {
        CollectionId$Query() => strings.searchEmpty,
        _ => null,
      };

  /// The trailing action of the section's header, or null for a title alone.
  ///
  /// Its label and semantic label are in the language of [strings]. Under an
  /// [arrangement] that [PanelArrangement.usesContextMenu] a page may leave an
  /// action to its context menu instead.
  CatalogSectionAction? actionOf(
    Collection collection,
    PanelStrings strings, {
    PanelArrangement arrangement = PanelArrangement.touch,
  }) => null;

  /// What a tap on the title of [collection]'s section reports to
  /// [onSectionAction], or null for a title that does nothing, the default.
  ///
  /// The whole header band outside its trailing action ([actionOf]) is the
  /// title's: a pack's header that opens the pack.
  String? titleActionOf(Collection collection) => null;

  /// The tag the default [leafOf] attaches to the cell of [item]: the host's
  /// opaque data, excluded from the cell's equality and never painted.
  Object? tagOf(CollectionItem item, Collection collection) => null;

  /// The cell for [item] of [collection].
  ///
  /// The default builds it from the item's descriptor when it has one, from the
  /// glyph for a bare unicode key, and from the key alone otherwise.
  CatalogLeaf leafOf(CollectionItem item, Collection collection) {
    final tag = tagOf(item, collection);
    final descriptor = item.descriptor;
    if (descriptor != null) {
      return CatalogLeaf.fromDescriptor(descriptor, tag: tag);
    }
    return switch (item.key) {
      ContentKey$Unicode(:final sequence) => CatalogLeaf.unicode(
        sequence,
        tag: tag,
      ),
      final key => CatalogLeaf(key: key, tag: tag),
    };
  }

  // --- Interaction ----------------------------------------------------------

  /// What a tap on [hit], a cell of [collection], picks; null for no pick.
  ///
  /// [searching] is true while the page shows search results. The default picks
  /// the cell's content under its own kind, from search when [searching], from
  /// recents for the recents collection and from a collection otherwise.
  CatalogPick? pickOf(
    CatalogLeafHit hit,
    Collection collection, {
    required bool searching,
  }) => CatalogPick(
    key: hit.leaf.key,
    kind: hit.leaf.semanticKind,
    source: searching
        ? PickSource.search
        : collection.id == CollectionId.recent
        ? PickSource.recents
        : PickSource.collection,
  );

  /// The text of the tooltip a mouse resting on [hit], a cell of
  /// [collection], shows; null for none, the default.
  ///
  /// Asked when the rest has lasted (see `CatalogLeafTooltip`), not when the
  /// mouse arrives, and only for a mouse: a finger has no hover.
  String? tooltipOf(CatalogLeafHit hit, Collection collection) => null;

  /// Whether [hit], a cell of [collection], shows the remove badge under a
  /// mouse (the pointer arrangement only): a cross at its corner that
  /// [onLeafRemove] answers. None by default.
  bool leafRemovable(CatalogLeafHit hit, Collection collection) => false;

  /// A click on the remove badge of [hit], a cell of [collection]: what it
  /// asks of [host]. Called only for a cell [leafRemovable] allows.
  void onLeafRemove(
    CatalogLeafHit hit,
    Collection collection,
    PanelPageHost host,
  ) {}

  /// The entries of the context menu a secondary click on [hit], a cell of
  /// [collection], opens, in the language of [strings]; empty for no menu (the
  /// click then does nothing at all).
  ///
  /// Asked only under an [arrangement] that [PanelArrangement.usesContextMenu]
  /// answers true for; the default has no menu.
  List<CatalogMenuEntry> menuOf(
    CatalogLeafHit hit,
    Collection collection,
    PanelStrings strings, {
    required PanelArrangement arrangement,
  }) => const [];

  /// The user chose the menu item [itemId] of the menu [menuOf] built for
  /// [hit]. [host] is the page's connection to the shell, where an item that
  /// asks the host something answers.
  void onMenuAction(
    CatalogLeafHit hit,
    Collection collection,
    String itemId,
    PanelPageHost host,
  ) {}

  /// How long a press on [hit] by a pointer of [kind] must last to be a long
  /// press, or null for the platform's timeout.
  ///
  /// Asked only where [hasLongPress] answered true. [Duration.zero] opens the
  /// long press as the press lands.
  Duration? longPressDelayOf(
    CatalogLeafHit hit,
    Collection collection,
    PointerDeviceKind kind,
  ) => null;

  /// Whether a long press on [hit] does anything.
  ///
  /// A cell that answers false keeps tap only, so a tap is not delayed by a
  /// press that would do nothing. Asked for every cell a press starts on.
  bool hasLongPress(CatalogLeafHit hit, Collection collection) => false;

  /// Begins the long press on [hit], or returns null to decline it.
  ///
  /// Only called where [hasLongPress] answered true. [context] is the page's.
  /// [kind] is the pointer that pressed, and [cellBounds] and [viewportBounds]
  /// the pressed cell and the catalogue's box in global coordinates, so a
  /// surface can be placed against both. [leafAt] names the cell under a
  /// global point as the finger moves on (the catalogue's
  /// `PanelCatalogController.leafAt`), for a surface that follows it from
  /// cell to cell (a content preview); null where there is no catalogue.
  CatalogLongPressSession? beginLongPress(
    BuildContext context,
    CatalogLeafHit hit,
    Collection collection,
    LongPressStartDetails details, {
    required PointerDeviceKind kind,
    required Rect cellBounds,
    required Rect viewportBounds,
    CatalogLeafHit? Function(Offset globalPosition)? leafAt,
  }) => null;

  /// The user tapped the header action [actionId] of [collection]'s section:
  /// its trailing action ([actionOf]) or its title ([titleActionOf]).
  ///
  /// [host] is the page's connection to the shell, where an action that asks
  /// the host something answers (for example `host.requestClearRecents`).
  /// [context] is the page's, for a surface the action opens, and [bounds]
  /// the action's button in global coordinates with [viewportBounds] the
  /// catalogue's, to place it against (null before layout).
  void onSectionAction(
    Collection collection,
    String actionId,
    PanelPageHost host, {
    BuildContext? context,
    Rect? bounds,
    Rect? viewportBounds,
  }) {}

  // --- A fresh open ---------------------------------------------------------

  /// Whether the page goes back to its start, its strip whole, when the panel
  /// is opened afresh (`PanelPageHost.freshOpen`).
  ///
  /// A page the user passes through on the way to one pick (stickers) starts
  /// each open from its top, where its first section and the strip's first
  /// tab are; a page whose place is the user's (emoji, read by category) keeps
  /// it. Whether an open is fresh at all is the presentation's decision: an
  /// open that is not keeps the place of every page. The default keeps it.
  bool get restartsOnFreshOpen => false;

  // --- Search ---------------------------------------------------------------

  /// How search takes the page over: at once by default.
  CatalogSearchTakeover get searchTakeover => CatalogSearchTakeover.atOnce;

  /// What stands in the middle of the page while a search found nothing, or
  /// null for the message [emptyMessageOf] gives in the results' section.
  Widget? buildNothingFound(BuildContext context) => null;

  // --- Chrome inside the page -----------------------------------------------

  /// Whether the strip is pinned at the bottom of the page, below the
  /// catalogue, rather than over it at the top. Asked per [arrangement]: a page
  /// that answers true for one reports the strip's extent to the shell
  /// (`PanelPageHost.reportBottomExtent`), so floating chrome stays above it.
  /// The default keeps the strip on top.
  ///
  /// A strip at the bottom is a fixed part of the page's column: it neither
  /// slides away nor is measured by [stripExtent].
  bool stripAtBottom(PanelArrangement arrangement) => false;

  /// The height of the strip [buildStrip] builds where it is on top (where
  /// [stripAtBottom] is false), or 0 for a policy with none.
  ///
  /// The page draws that strip over the catalogue and pads the catalogue by this
  /// much, so the strip's own layout must be exactly this tall.
  double get stripExtent => 0;

  /// Whether the strip on top slides away as the user reads on and returns as
  /// they read back, where the arrangement lets a header slide.
  ///
  /// False pins it: it stays whole whatever the scroll, and only search takes
  /// it away. A page whose strip is how the user gets around a long list of
  /// sets (stickers) keeps it in reach; one read by category (emoji) gives
  /// the room back to the content. The default slides.
  bool get stripSlidesAway => true;

  /// Whether the hairline under the strip shows at all times, rather than
  /// while content passes beneath.
  bool get stripKeepsHairline => false;

  /// The strip (a category or set strip) shown with the catalogue while
  /// browsing, or null for none: over the top of it, or below it where
  /// [stripAtBottom].
  ///
  /// The page owns the strip: [strip] gives it the sections to show and the
  /// jump to one. It reads the arrangement it is drawn for from
  /// `PanelArrangementScope`. At the top it slides away as the user reads on
  /// and returns as they read back (unless [stripSlidesAway] is false), and
  /// it is not part of the page while search
  /// is open or results are shown; at the bottom it stays, and only results
  /// take it away.
  Widget? buildStrip(BuildContext context, CatalogStripHandle strip) => null;
}
