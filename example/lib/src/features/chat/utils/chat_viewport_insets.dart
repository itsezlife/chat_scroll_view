import 'dart:math' as math;
import 'dart:ui' show Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:panel_presentation/panel_presentation.dart';

/// Aggregates host chrome into the reserved insets a chat viewport consumes
/// (`docs/architecture/14-host-chrome-insets.md`).
///
/// ```text
/// bottomPadding = composer extent + max(safe bottom, occupancy.bottom)
/// inlineEnd     = presentation occupancy.inlineEnd   // applied in layout
/// topPadding    = safe top + header bar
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
       _chromeBottom = ValueNotifier<double>(0),
       _inlineEnd = ValueNotifier<double>(0) {
    _publishBottom();
    composerExtent.addListener(_publishBottom);
    occupancy.addListener(_publishBottom);
  }

  /// What the viewport reserves for the composer, without the bottom band,
  /// until the composer has published its first extent, so the first frame is
  /// not zero.
  static const double composerSeed = 64;

  final ValueListenable<double> _composerExtent;
  final ValueListenable<PanelOccupancy> _occupancy;
  double _safeTop;
  double _safeBottom = 0;
  double _headerBar = 0;
  bool _composerShown = true;
  var _disposed = false;

  final ValueNotifier<double> _topPadding;
  final ValueNotifier<double> _bottomPadding;
  final ValueNotifier<double> _chromeBottom;
  final ValueNotifier<double> _inlineEnd;

  /// Reserved top inset for the viewport `topPadding`.
  ///
  /// `safeTop + header bar`: the header keeps its height in every mode
  /// (the chat, the search, the message selection).
  ValueListenable<double> get topPadding => _topPadding;

  /// Reserved bottom inset for the viewport `bottomPadding`.
  ///
  /// The composer extent (the [composerSeed] before it is known) plus the
  /// presentation's bottom occupancy. Overlay chrome positions against this
  /// value and does not contribute to it.
  ValueListenable<double> get bottomPadding => _bottomPadding;

  /// The bottom inset the chrome itself takes (the composer and the band
  /// under it), without the floor ([setBottomFloor]): what the fade under
  /// the composer covers.
  ValueListenable<double> get chromeBottom => _chromeBottom;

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

  /// Whether the chat shows its composer. A chat in preview builds none:
  /// the viewport then reserves the bottom safe area alone, no composer
  /// extent and no occupancy (no keyboard or panel opens there).
  void setComposerShown({required bool shown}) {
    if (_composerShown == shown) return;
    _composerShown = shown;
    _publishBottom();
  }

  /// The least the bottom inset is, whatever the composer and the
  /// occupancy say: while a chat in preview turns into the full chat, the
  /// band's edge stays where the card's was ([PreviewExpandHold]) and comes
  /// down to the composer as the floor goes back to 0.
  void setBottomFloor(double value) {
    if (_bottomFloor == value) return;
    _bottomFloor = value;
    _publishBottom();
  }

  double _bottomFloor = 0;

  /// Stops following the composer and the presentation and releases every
  /// notifier this object owns; the two observables it was given stay theirs.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _composerExtent.removeListener(_publishBottom);
    _occupancy.removeListener(_publishBottom);
    _topPadding.dispose();
    _bottomPadding.dispose();
    _chromeBottom.dispose();
    _inlineEnd.dispose();
  }

  void _publishTop() {
    _topPadding.value = _safeTop + _headerBar;
  }

  void _publishBottom() {
    final extent = _composerExtent.value;
    final occupancy = _occupancy.value;
    final chrome = _composerShown
        ? (extent > 0 ? extent : composerSeed) +
              math.max(_safeBottom, occupancy.bottom)
        : _safeBottom;
    _chromeBottom.value = chrome;
    _bottomPadding.value = math.max(chrome, _bottomFloor);
    _inlineEnd.value = occupancy.inlineEnd;
  }
}

/// How a chat that was a preview keeps its rows where they were as it
/// becomes the full chat: the card it stood in snaps to the window, its
/// header takes the status bar and its composer comes in, and none of that
/// may move a row.
///
/// The viewport keeps its rows against the band's bottom edge at the tail
/// (it grows with the box) and against its top elsewhere, and moves them
/// with any change of the bottom inset. So the edge is held where the
/// card's was by a floor under the bottom inset
/// ([ChatViewportInsets.setBottomFloor]); off the tail, the box's top
/// moving up and the inset growing are scrolled back. The floor then goes
/// back to 0, and the rows come down to the composer with it.
@immutable
final class PreviewExpandHold {
  const PreviewExpandHold._({required this.floor, required this.scroll});

  /// The hold for a chat whose box stood at [card] (global, as drawn) and
  /// now fills [window], its bottom inset [bottomPadding] until now, at
  /// the tail or not ([atTail]).
  factory PreviewExpandHold.of({
    required Rect card,
    required Size window,
    required double bottomPadding,
    required bool atTail,
  }) {
    final floor = math.max(0, window.height - card.bottom) + bottomPadding;
    return PreviewExpandHold._(
      floor: floor.toDouble(),
      scroll: atTail ? 0 : card.top + floor - bottomPadding,
    );
  }

  /// The bottom inset's floor: the window's bottom less the card's band
  /// edge.
  final double floor;

  /// What to scroll by (older content down) as the box grows; 0 at the
  /// tail, where the viewport follows the box's bottom itself.
  final double scroll;
}
