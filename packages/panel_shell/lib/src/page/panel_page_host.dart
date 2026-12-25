import 'dart:ui' show Rect;

import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:panel_shell/src/controller/panel_search_state.dart';
import 'package:panel_shell/src/page/page_controller_registry.dart';
import 'package:panel_shell/src/scroll/page_scroll_activity.dart';

/// A claim kept by a page on the host's auto-hide, from
/// [PanelPageHost.holdAutoHide].
abstract interface class PanelPageHold {
  /// Releases the claim. Idempotent: only the first call counts.
  void release();
}

/// A page's whole connection to the shell, handed to its builder.
///
/// Everything flows through typed calls and listenables: the shell reaches
/// into no page state and a page reaches into no shell state. Which page a
/// host speaks for is fixed; the host of a page that is not selected keeps its
/// state readable but its reports (scroll activity, progress, counts) are
/// dropped, because only the selected page drives shared chrome.
abstract interface class PanelPageHost {
  /// The id of the page this host belongs to.
  String get pageId;

  /// The search state the page follows: when to show results, for which query.
  ///
  /// The query survives page switches, so a page that becomes selected while
  /// a search is open finds the current query here and shows its results.
  ValueListenable<PanelSearchState> get search;

  /// Whether this page is the selected one.
  ValueListenable<bool> get isActive;

  /// Signals when the user selects the tab of this page while it is already
  /// selected; pages conventionally scroll to their start.
  Listenable get reselected;

  /// Where the page keeps controllers that outlive its widget.
  PageControllerRegistry get controllers;

  /// Whether the panel is on screen, including while it slides in or out, as
  /// the presentation reported it.
  ///
  /// The pause signal of work that is pointless when nothing is seen, such as
  /// baking glyphs. The same observable for every page.
  ValueListenable<bool> get panelVisible;

  /// Whether the panel is moving in or out, as the presentation reported it.
  ///
  /// The pause signal of work that would drop frames during the motion.
  ValueListenable<bool> get panelOpening;

  /// Signals when the panel is opened afresh: the presentation that shows it
  /// asks every page to come back as a new open shows it.
  ///
  /// The page decides what that is for its content: a page whose place is a
  /// passing one goes back to its start (and brings back whatever chrome
  /// reading on slid away), a page whose place is the user's keeps it. It
  /// arrives before the panel is reported visible, and only where the
  /// presentation opens afresh: an open that keeps every page's place (a
  /// popup, a dock) never signals. The same signal for every page, whether
  /// or not it is selected. A page that keeps its place in a
  /// [PanelPageController] follows it there, so a page that is not mounted
  /// when the panel opens comes back at the right place too.
  Listenable get freshOpen;

  /// Reports that the user picked [key], content of [kind], to be filed under
  /// the recents of [recentsKind] ([kind] when omitted); the shell publishes
  /// [ContentPicked] with [source]. [bounds] is where the picked cell is on the
  /// screen.
  void pick(
    ContentKey key, {
    required SemanticKind kind,
    SemanticKind? recentsKind,
    PickSource source = PickSource.collection,
    Rect? bounds,
  });

  /// Reports that the user asked to clear the recents of [kind]; the shell
  /// publishes [ClearRecentsRequested].
  void requestClearRecents(SemanticKind kind);

  /// Reports that the user asked to copy [key] of [kind]; the shell publishes
  /// [ContentCopyRequested].
  void requestCopy(ContentKey key, {required SemanticKind kind});

  /// Reports that the user asked to forget [key] in the recents of [kind]; the
  /// shell publishes [RecentRemoveRequested].
  void requestRemoveRecent(ContentKey key, {required SemanticKind kind});

  /// Reports that the user asked for [edit] of their content library; the
  /// shell publishes [LibraryEditRequested].
  void requestLibraryEdit(LibraryEdit edit);

  /// Reports that the user asked to see the pack [id]; the shell publishes
  /// [PackRequested].
  void requestPack(PackId id);

  /// Asks that a presentation which dismisses itself (a popup that closes
  /// when the pointer leaves it) stays open until the returned hold is
  /// released.
  ///
  /// A page takes one the moment it opens a surface the pointer will move
  /// onto (a context menu, a variant picker): such a surface sits outside the
  /// panel's own box, so without a hold the move onto it reads as leaving the
  /// panel. Holds are counted, from every page, and published as
  /// `PanelShellController.autoHideHolds`; the host forwards them to its
  /// presentation, because the shell and its pages know no presentation.
  /// Release when the surface closes, and when the page goes away with it
  /// open. Holds taken after the shell is disposed are inert.
  PanelPageHold holdAutoHide();

  /// Withdraws the search field's focus intent, keeping search open: the soft
  /// keyboard goes away so the user can see the results. A page calls it when
  /// the user takes hold of its content.
  ///
  /// Only the selected page is heard.
  void releaseSearchFocus();

  /// Reports what the page's scroll is doing; drives the bottom bar.
  void reportScrollActivity(PageScrollActivity activity);

  /// Reports whether a search for the current query is in flight; the search
  /// field shows progress while [busy].
  void reportSearchProgress({required bool busy});

  /// Reports how tall the strip the page pins at the bottom of its own box is,
  /// or 0 when it pins none (also when the strip is not shown at the moment).
  ///
  /// Under the pointer arrangement the shell's floating bar rises by the
  /// extent of the selected page, so it does not cover the strip. The shell
  /// keeps the last extent of every page; a page reports a change, not every
  /// frame.
  void reportBottomExtent(double extent);

  /// Reports that a search settled on [count] results; the shell announces it.
  void reportSearchResultCount(int count);
}
