import 'dart:ui' show Rect;

import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// The one outward effect type of the panel: everything the panel asks its
/// host to do or tells it has happened.
///
/// The host listens to `PanelShellController.events` with a single handler and
/// switches over this sealed family. The panel performs none of these
/// effects itself: it inserts nothing into a composer and writes no recents.
/// On [ContentPicked] the host inserts the content and calls
/// `RecentsStore.record`; on [BackspaceRequested] it edits its own input.
///
/// Events are facts about user intent, published after the shell's own state
/// already reflects them, so a handler reading the controller sees the state
/// the event is about.
@immutable
sealed class PanelEvent {
  const PanelEvent();

  /// The user picked [key] of [kind] from [source]; see [ContentPicked].
  const factory PanelEvent.contentPicked({
    required ContentKey key,
    required SemanticKind kind,
    PickSource source,
  }) = ContentPicked;

  /// The user asked to delete one character; see [BackspaceRequested].
  const factory PanelEvent.backspaceRequested() = BackspaceRequested;

  /// The user invoked [actionId] of page [pageId]; see [ActionInvoked].
  const factory PanelEvent.actionInvoked({
    required String pageId,
    required String actionId,
  }) = ActionInvoked;

  /// The user asked to clear the recents of [kind]; see
  /// [ClearRecentsRequested].
  const factory PanelEvent.clearRecentsRequested({required SemanticKind kind}) =
      ClearRecentsRequested;

  /// The user asked to copy [key] of [kind]; see [ContentCopyRequested].
  const factory PanelEvent.contentCopyRequested({
    required ContentKey key,
    required SemanticKind kind,
  }) = ContentCopyRequested;

  /// The user asked to forget [key] of [kind] in the recents; see
  /// [RecentRemoveRequested].
  const factory PanelEvent.recentRemoveRequested({
    required ContentKey key,
    required SemanticKind kind,
  }) = RecentRemoveRequested;

  /// The user asked for [edit] of their content library; see
  /// [LibraryEditRequested].
  const factory PanelEvent.libraryEditRequested(LibraryEdit edit) =
      LibraryEditRequested;

  /// The user asked to see the pack [id]; see [PackRequested].
  const factory PanelEvent.packRequested(PackId id) = PackRequested;

  /// The selected page changed to [pageId]; see [PageChanged].
  const factory PanelEvent.pageChanged(String pageId) = PageChanged;

  /// The user tried page [pageId], which is not available; see [PageDenied].
  const factory PanelEvent.pageDenied(String pageId) = PageDenied;

  /// Search mode opened; see [SearchOpened].
  const factory PanelEvent.searchOpened() = SearchOpened;

  /// Search mode closed; see [SearchClosed].
  const factory PanelEvent.searchClosed() = SearchClosed;
}

/// The user picked [key], content of [kind], from [source].
///
/// The host decides what the pick does by [kind] (a custom emoji is not
/// text), and whether it counts: it reports it to a `RecentsStore` under
/// [recentsKind] with [source]; a pick from [PickSource.search] is ignored by
/// the store by contract, so the host may pass every pick through.
final class ContentPicked extends PanelEvent {
  /// A pick of [key], content of [kind], made from [source] and filed under
  /// the recents of [recentsKind] ([kind] when omitted).
  const ContentPicked({
    required this.key,
    required this.kind,
    SemanticKind? recentsKind,
    this.source = PickSource.collection,
    this.bounds,
  }) : recentsKind = recentsKind ?? kind;

  /// Identity of the picked content.
  final ContentKey key;

  /// What the content is, as in every other event about content
  /// ([ContentCopyRequested.kind]).
  final SemanticKind kind;

  /// The recents list the pick is filed under, which the page chooses: its
  /// content's own [kind], or one list for several kinds, as the emoji page
  /// files custom emoji with the unicode ones. Recents events
  /// ([RecentRemoveRequested], [ClearRecentsRequested]) name the list the same
  /// way.
  final SemanticKind recentsKind;

  /// Where in the page the pick was made: a browsable collection, the recents
  /// list or search results.
  final PickSource source;

  /// Where the picked cell was on the screen, for a host that moves the
  /// content from there; null when the page does not know. Not part of what
  /// the event equals.
  final Rect? bounds;

  @override
  bool operator ==(Object other) =>
      other is ContentPicked &&
      other.key == key &&
      other.kind == kind &&
      other.recentsKind == recentsKind &&
      other.source == source;

  @override
  int get hashCode => Object.hash(key, kind, recentsKind, source);

  @override
  String toString() => 'ContentPicked($key, $kind, $recentsKind, $source)';
}

/// The user asked to delete the previous character of the host's input.
///
/// Published for a page action that declares itself as the backspace action,
/// once per tap and once per repeat while the control is held.
final class BackspaceRequested extends PanelEvent {
  /// A request to delete one character.
  const BackspaceRequested();

  @override
  bool operator ==(Object other) => other is BackspaceRequested;

  @override
  int get hashCode => (BackspaceRequested).hashCode;

  @override
  String toString() => 'BackspaceRequested()';
}

/// The user invoked the bottom-bar action [actionId] of page [pageId].
///
/// Backspace and search actions have their own effects
/// ([BackspaceRequested], `PanelShellController.openSearch`) and do not
/// arrive here.
final class ActionInvoked extends PanelEvent {
  /// An invocation of the action [actionId] declared by page [pageId].
  const ActionInvoked({required this.pageId, required this.actionId});

  /// The page that declared the action.
  final String pageId;

  /// The action's id, unique within its page.
  final String actionId;

  @override
  bool operator ==(Object other) =>
      other is ActionInvoked &&
      other.pageId == pageId &&
      other.actionId == actionId;

  @override
  int get hashCode => Object.hash(pageId, actionId);

  @override
  String toString() => 'ActionInvoked($pageId, $actionId)';
}

/// The user asked to clear the recents of [kind].
///
/// The panel never clears them: the host confirms with the user if it wants
/// to, then calls `RecentsStore.clear(kind: kind)`.
final class ClearRecentsRequested extends PanelEvent {
  /// A request to clear the recents filed under [kind].
  const ClearRecentsRequested({required this.kind});

  /// The kind of the recents list the user long-pressed.
  final SemanticKind kind;

  @override
  bool operator ==(Object other) =>
      other is ClearRecentsRequested && other.kind == kind;

  @override
  int get hashCode => Object.hash(ClearRecentsRequested, kind);

  @override
  String toString() => 'ClearRecentsRequested($kind)';
}

/// The user asked to copy [key] of [kind] to the clipboard.
///
/// The panel copies nothing: the host puts a representation of the content on
/// the clipboard (for a unicode key, its text) and shows whatever feedback it
/// wants.
final class ContentCopyRequested extends PanelEvent {
  /// A request to copy [key], whose semantic kind is [kind].
  const ContentCopyRequested({required this.key, required this.kind});

  /// Identity of the content to copy.
  final ContentKey key;

  /// The semantic kind of the content.
  final SemanticKind kind;

  @override
  bool operator ==(Object other) =>
      other is ContentCopyRequested && other.key == key && other.kind == kind;

  @override
  int get hashCode => Object.hash(ContentCopyRequested, key, kind);

  @override
  String toString() => 'ContentCopyRequested($key, $kind)';
}

/// The user asked to forget [key] in the recents of [kind].
///
/// The panel never writes recents: the host calls
/// `RecentsStore.remove(key, kind: kind)`.
final class RecentRemoveRequested extends PanelEvent {
  /// A request to remove [key] from the recents filed under [kind].
  const RecentRemoveRequested({required this.key, required this.kind});

  /// Identity of the content to forget.
  final ContentKey key;

  /// The kind of the recents list it is in.
  final SemanticKind kind;

  @override
  bool operator ==(Object other) =>
      other is RecentRemoveRequested && other.key == key && other.kind == kind;

  @override
  int get hashCode => Object.hash(RecentRemoveRequested, key, kind);

  @override
  String toString() => 'RecentRemoveRequested($key, $kind)';
}

/// The user asked for [edit] of their content library: add a sticker to the
/// favourites or take it out, save a GIF or delete it, forget a recent
/// sticker.
///
/// The panel edits no library: the host calls `ContentLibrary.apply` with the
/// edit, with whatever undo window its feedback offers, and shows that
/// feedback (a limit reached, an undo) itself.
final class LibraryEditRequested extends PanelEvent {
  /// A request to apply [edit].
  const LibraryEditRequested(this.edit);

  /// The edit, as the library takes it.
  final LibraryEdit edit;

  @override
  bool operator ==(Object other) =>
      other is LibraryEditRequested && other.edit == edit;

  @override
  int get hashCode => Object.hash(LibraryEditRequested, edit);

  @override
  String toString() => 'LibraryEditRequested($edit)';
}

/// The user asked to see the pack [id] (a content preview's "View pack").
///
/// The panel shows no pack: the host opens its pack sheet for [id], or does
/// nothing where it has none.
final class PackRequested extends PanelEvent {
  /// A request to show the pack [id].
  const PackRequested(this.id);

  /// The pack, by its id.
  final PackId id;

  @override
  bool operator ==(Object other) => other is PackRequested && other.id == id;

  @override
  int get hashCode => Object.hash(PackRequested, id);

  @override
  String toString() => 'PackRequested(${id.value})';
}

/// The selected page changed to [pageId].
final class PageChanged extends PanelEvent {
  /// A change of the selected page to [pageId].
  const PageChanged(this.pageId);

  /// The page now selected.
  final String pageId;

  @override
  bool operator ==(Object other) =>
      other is PageChanged && other.pageId == pageId;

  @override
  int get hashCode => Object.hash(PageChanged, pageId);

  @override
  String toString() => 'PageChanged($pageId)';
}

/// The user tried to select page [pageId], whose availability is dimmed: a
/// tap on its tab, a swipe onto it or a shortcut.
///
/// The selection did not change, and the shell shows the page's hint at its
/// tab. Published at most once per `PanelShellController.deniedRepeatWindow`
/// for a page, so a burst of taps is one attempt. The host reports it as the
/// attempt of whatever made the page unavailable (a sticker the chat does
/// not allow) through its own feedback; the shell knows no reason.
final class PageDenied extends PanelEvent {
  /// An attempt on the dimmed page [pageId].
  const PageDenied(this.pageId);

  /// The page tried.
  final String pageId;

  @override
  bool operator ==(Object other) =>
      other is PageDenied && other.pageId == pageId;

  @override
  int get hashCode => Object.hash(PageDenied, pageId);

  @override
  String toString() => 'PageDenied($pageId)';
}

/// Search mode opened.
///
/// A presentation that grows the panel for search, and one that hands the
/// keyboard over, reads this as its signal.
final class SearchOpened extends PanelEvent {
  /// Search mode opened.
  const SearchOpened();

  @override
  bool operator ==(Object other) => other is SearchOpened;

  @override
  int get hashCode => (SearchOpened).hashCode;

  @override
  String toString() => 'SearchOpened()';
}

/// Search mode closed.
final class SearchClosed extends PanelEvent {
  /// Search mode closed.
  const SearchClosed();

  @override
  bool operator ==(Object other) => other is SearchClosed;

  @override
  int get hashCode => (SearchClosed).hashCode;

  @override
  String toString() => 'SearchClosed()';
}
