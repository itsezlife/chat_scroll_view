import 'dart:math' as math;
import 'dart:ui' show Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:panel_presentation/panel_presentation.dart';

/// Aggregates host chrome into the reserved insets a chat viewport consumes
/// (`docs/architecture/14-host-chrome-insets.md`).
///
/// ```text
/// bottomPadding = composer extent + max(safe bottom, occupancy.bottom)
///                 (previewGap while the composer is not shown: a preview)
/// inlineEnd     = presentation occupancy.inlineEnd   // applied in layout
/// topPadding    = safe top + header bar + header panels
/// ```
///
/// The composer extent leaves out the bottom safe-area pad; the host adds the
/// band here, as the larger of the safe area and the occupancy (which already
/// holds the live soft keyboard, safe area included, so the keyboard is not
/// added a second time). The composer draws the part of the band the
/// occupancy has not covered yet as its own pad, so the two always agree, and
/// the sum is computed from the occupancy at once rather than from a
/// measurement that arrives a frame after the layout it measures: the chat
/// never reads a padding the composer has not got yet. Overlay chrome that
/// only reads the reserved edge (the page-down button) takes [bottomPadding]
/// and adds nothing to it.
///
/// It follows the two observables it is given and disposes neither: their
/// owners do.
final class ChatViewportInsets {
  /// Aggregates [composerExtent] and [occupancy] into the reserved insets.
  ChatViewportInsets({
    required ValueListenable<double> composerExtent,
    required ValueListenable<PanelOccupancy> occupancy,
    double safeTop = 0,
  }) : _composerExtent = composerExtent,
       _occupancy = occupancy,
       _safeTop = safeTop,
       _topPadding = ValueNotifier<double>(safeTop),
       _bottomPadding = ValueNotifier<double>(0),
       _inlineEnd = ValueNotifier<double>(0) {
    _publishBottom();
    composerExtent.addListener(_publishBottom);
    occupancy.addListener(_publishBottom);
  }

  /// What the viewport reserves for the composer, without the bottom band,
  /// until the composer has published its first extent, so the first frame is
  /// not zero.
  static const double composerSeed = 64;

  /// What the viewport keeps under its newest row while the composer is not
  /// shown (a preview): the list's own bottom padding, the gap a chat keeps
  /// over its composer's island, with no island and no safe band under it.
  static const double previewGap = 16;

  final ValueListenable<double> _composerExtent;
  final ValueListenable<PanelOccupancy> _occupancy;
  double _safeTop;
  double _safeBottom = 0;
  double _headerBar = 0;
  double _headerPanels = 0;
  bool _composerShown = true;
  var _disposed = false;

  final ValueNotifier<double> _topPadding;
  final ValueNotifier<double> _bottomPadding;
  final ValueNotifier<double> _inlineEnd;

  /// Reserved top inset for the viewport `topPadding`.
  ///
  /// `safeTop + header bar + header panels`: the header keeps its height in every mode
  /// (the chat, the search, the message selection).
  ValueListenable<double> get topPadding => _topPadding;

  /// Reserved bottom inset for the viewport `bottomPadding`.
  ///
  /// The composer extent (the [composerSeed] before it is known) plus the
  /// presentation's bottom occupancy. Overlay chrome positions against this
  /// value and does not contribute to it.
  ValueListenable<double> get bottomPadding => _bottomPadding;

  /// The width a docked presentation takes at the end edge; zero otherwise.
  ///
  /// Not padding: the host shrinks the whole chat region by it in layout,
  /// mirrored in right-to-left text.
  ValueListenable<double> get inlineEnd => _inlineEnd;

  /// Persistent top safe-area inset (status bar / notch).
  ///
  /// Hosts push `MediaQuery.viewPadding.top` from `didChangeDependencies` so
  /// rotation and inset changes republish.
  void setSafeTop(double value) {
    if (_safeTop == value) return;
    _safeTop = value;
    _publishTop();
  }

  /// Persistent bottom safe-area inset (home indicator, navigation bar): the
  /// least the chat keeps clear under the composer.
  ///
  /// Hosts push `MediaQuery.viewPadding.bottom` from `didChangeDependencies`.
  void setSafeBottom(double value) {
    if (_safeBottom == value) return;
    _safeBottom = value;
    _publishBottom();
  }

  /// The height of the chat's own header below the safe area, which stays
  /// over the top of the chat in each of its modes.
  void setHeaderBar(double value) {
    if (_headerBar == value) return;
    _headerBar = value;
    _publishTop();
  }

  /// The height of the rows under the header now (what plays), which move with
  /// it as they come and go.
  void setHeaderPanels(double value) {
    if (_headerPanels == value) return;
    _headerPanels = value;
    _publishTop();
  }

  /// Whether the chat shows its composer. A chat in preview builds none and
  /// keeps no room for it: no composer extent, no safe band (the card ends
  /// above the window's bottom) and no occupancy (no keyboard or panel
  /// opens in a preview); only [previewGap] stays under its newest row. Shown
  /// again (the expand's start), the composer's room comes back at once,
  /// in the frame the card snaps to the window, and the rows move up over
  /// it in that frame.
  void setComposerShown({required bool shown}) {
    if (_composerShown == shown) return;
    _composerShown = shown;
    _publishBottom();
  }

  /// Stops following the composer and the presentation and releases every
  /// notifier this object owns; the two observables it was given stay theirs.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _composerExtent.removeListener(_publishBottom);
    _occupancy.removeListener(_publishBottom);
    _topPadding.dispose();
    _bottomPadding.dispose();
    _inlineEnd.dispose();
  }

  void _publishTop() {
    _topPadding.value = _safeTop + _headerBar + _headerPanels;
  }

  void _publishBottom() {
    final extent = _composerExtent.value;
    final occupancy = _occupancy.value;
    final composer = extent > 0 ? extent : composerSeed;
    _bottomPadding.value = _composerShown
        ? composer + math.max(_safeBottom, occupancy.bottom)
        : previewGap;
    _inlineEnd.value = occupancy.inlineEnd;
  }
}

/// How far a chat that was a preview scrolls, off its tail, as it becomes
/// the full chat, so that its rows keep their distance to the bottom of
/// the band: the card's edge in the preview (no composer room there), the
/// composer's top once expanded.
///
/// The card the chat stood in snaps to the window, the composer's room is
/// reserved in that frame, and the chat relayouts at once (a list laid out
/// from its bottom, as the chat's messages are): its rows go up with the
/// band's bottom edge, under the card's bounce, and nothing settles after. The viewport keeps its rows against the band's
/// bottom edge at the tail itself; elsewhere it keeps them against its top
/// and moves them with a change of the bottom inset, so the box's growth
/// is scrolled back by hand: older content goes down by as much as the box
/// grew. The bottom inset's change needs nothing: the viewport moves the
/// rows with it, as a list laid out from its bottom does.
abstract final class PreviewExpandShift {
  /// What to scroll by (older content down) for a chat whose box stood at
  /// [card] (global, as drawn) and now fills [window].
  static double of({required Rect card, required Size window}) =>
      math.max(0, window.height - card.height).toDouble();
}
