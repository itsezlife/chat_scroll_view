import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_header_tokens.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The geometry of the chat list's header: an opaque bar of the list's
/// colour under the status bar, a search band under it that collapses as
/// the rows scroll, and the folder tabs riding on the band's bottom.
///
/// Unlike a page's header of glass pills (`GlassHeaderBar`), nothing of
/// the list shows through the bar or the band; the rows scroll under the
/// tabs, behind the strip's fade of the list's colour and the pill's
/// glass.
abstract final class ChatListHeaderMetrics {
  /// The bar's height under the status bar: 56 on a phone held upright,
  /// 48 on a phone on its side, 58 on a large screen.
  static double barHeightOf(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.shortestSide >= 600) return 58;
    return size.width > size.height ? 48 : 56;
  }

  /// The search band's height under the bar.
  static const double band = 48;

  /// The title's size.
  static const double titleSize = 20;

  /// From the bar's start to the title, with no back before it.
  static const double titleStart = 18;

  /// The back cell's width at the bar's start; the title follows it at
  /// [titleStart] more.
  static const double backExtent = 54;

  /// One icon cell's width.
  static const double cellExtent = 48;

  /// The radius of a cell's press ink.
  static const double inkRadius = 20;

  /// An icon's size.
  static const double iconSize = 24;

  /// From the last cell to the bar's end.
  static const double endInset = 5;

  /// The search field's room from the screen's sides.
  static const double fieldSide = 11;

  /// The search field's height.
  static const double fieldHeight = 40;

  /// The search field's top under the bar, with the band open.
  static const double fieldTop = 2;

  /// From the field's start to its glyph.
  static const double fieldGlyphStart = 12;

  /// From the field's start to its hint.
  static const double fieldTextStart = 44;

  /// The hint's size.
  static const double fieldTextSize = 15;

  /// How far the tabs' strip reaches up into the band, with the field
  /// shown.
  static const double tabsOverlap = 4;

  /// How far the rows scroll past the band's collapse before the bar casts
  /// its shadow.
  static const double shadowSlop = 5;

  /// The selection's count's size.
  static const double countSize = 18;

  /// "Done"'s size.
  static const double doneSize = 15;

  /// "Done"'s room each side of its word.
  static const double donePad = 4;

  /// From "Done" to the bar's end.
  static const double doneEnd = 10;
}

/// The chat list header's state over time: how far the band has collapsed
/// with the rows, the selection taking the bar over, the tabs' edit mode,
/// the shadow and the bar's search cell, each one factor, and what they
/// make of the layout.
///
/// The screen feeds it ([scrolled], [selecting], [editing]) and lays its
/// parts out from the derived values; nothing here builds a widget.
final class ChatListHeaderMotion extends ChangeNotifier {
  /// The header's motion, its animations on [vsync].
  ChatListHeaderMotion({required TickerProvider vsync})
    : _selection = AnimationController(
        vsync: vsync,
        duration: ChromeHeaderTiming.selection.duration,
      ),
      _edit = AnimationController(
        vsync: vsync,
        duration: ChromeHeaderTiming.control.duration,
      ),
      _done = AnimationController(
        vsync: vsync,
        duration: ChromeHeaderTiming.done.duration,
      ),
      _shadow = AnimationController(
        vsync: vsync,
        duration: ChromeHeaderTiming.shadow.duration,
      ),
      _searchCell = AnimationController(
        vsync: vsync,
        duration: ChromeHeaderTiming.control.duration,
      ),
      _cells = AnimationController(
        vsync: vsync,
        duration: ChromeHeaderTiming.selectionCells.duration,
      ),
      _tabs = AnimationController(
        vsync: vsync,
        duration: ChromeFilterTabsTiming.visibility.duration,
      ) {
    for (final controller in [
      _selection,
      _edit,
      _done,
      _shadow,
      _searchCell,
      _cells,
      _tabs,
    ]) {
      controller.addListener(notifyListeners);
    }
  }

  final AnimationController _selection;
  final AnimationController _edit;
  final AnimationController _done;
  final AnimationController _shadow;
  final AnimationController _searchCell;
  final AnimationController _cells;
  final AnimationController _tabs;
  double _scrolled = 0;
  bool _selecting = false;
  bool _editing = false;
  bool _tabbed = false;

  /// Hears how far the shown list's rows are scrolled past its top.
  void scrolled(double pixels) {
    final scrolled = math.max<double>(0, pixels);
    if (scrolled == _scrolled) return;
    _scrolled = scrolled;
    _follow();
    notifyListeners();
  }

  /// Whether chats are selected: the selection's bar replaces the title's
  /// and the band collapses.
  set selecting(bool value) {
    if (value == _selecting) return;
    _selecting = value;
    if (value) {
      // The commands grow in from a tenth of their height each time the
      // selection starts.
      _cells.forward(from: 0);
      _selection.forward();
    } else {
      _selection.reverse();
    }
    _follow();
  }

  /// Whether the tabs are in their edit mode: the bar's cells and the
  /// field go, "Done" comes.
  set editing(bool value) {
    if (value == _editing) return;
    _editing = value;
    if (value) {
      _edit.forward();
      _done.forward();
    } else {
      _edit.reverse();
      _done.reverse();
    }
    _follow();
  }

  /// Whether there are folder tabs under the band; with [animate] false they
  /// are there, or gone, at once.
  void showTabs({required bool shown, bool animate = true}) {
    if (shown == _tabbed) return;
    _tabbed = shown;
    final to = shown ? 1.0 : 0.0;
    if (!animate) {
      _tabs.value = to;
    } else {
      _tabs.animateTo(to, curve: ChromeFilterTabsTiming.visibility.curve);
    }
  }

  // The factors with a target of their own: the shadow and the search cell.
  void _follow() {
    _drive(
      _shadow,
      on:
          _scrolled >
          ChatListHeaderMetrics.band + ChatListHeaderMetrics.shadowSlop,
    );
    _drive(_searchCell, on: _fieldShown <= 0.01);
  }

  void _drive(AnimationController controller, {required bool on}) {
    if (on &&
        controller.status != AnimationStatus.forward &&
        controller.value < 1) {
      controller.forward();
    } else if (!on &&
        controller.status != AnimationStatus.reverse &&
        controller.value > 0) {
      controller.reverse();
    }
  }

  // --- Factors ---------------------------------------------------------------

  /// How far the band has collapsed with the rows, 0 to the band.
  double get collapsed =>
      _scrolled.clamp(0, ChatListHeaderMetrics.band).toDouble();

  /// The selection's factor, eased.
  double get selection =>
      ChromeHeaderTiming.selection.curve.transform(_selection.value);

  /// The edit mode's factor, eased: the bar's cells and the field go by it.
  double get edit => ChromeHeaderTiming.control.curve.transform(_edit.value);

  /// "Done"'s opacity.
  double get done => ChromeHeaderTiming.done.curve.transform(_done.value);

  /// The shadow's opacity.
  double get shadow => ChromeHeaderTiming.shadow.curve.transform(_shadow.value);

  /// The bar's search cell's factor (shown once the field has gone).
  double get searchCell =>
      ChromeHeaderTiming.control.curve.transform(_searchCell.value) *
      (1 - edit);

  /// The factor of the bar's other cells (settings, the overflow).
  double get cells => 1 - edit;

  /// The selection's commands' height, a fraction of their own.
  double get selectionCells => lerpDouble(
    ChromeHeaderTiming.selectionCellScale,
    1,
    ChromeHeaderTiming.selectionCells.curve.transform(_cells.value),
  )!;

  // The field's opacity by the scroll and the selection alone.
  double get _fieldShown =>
      (1 - collapsed / ChatListHeaderMetrics.band) * (1 - selection);

  /// The search field's opacity.
  double get fieldOpacity => _fieldShown * (1 - edit);

  // --- Layout ----------------------------------------------------------------

  /// The band's height still showing under the bar.
  double get bandShown =>
      (ChatListHeaderMetrics.band - collapsed) * (1 - selection);

  /// How far the search field has moved up under the bar.
  double get fieldShift => ChatListHeaderMetrics.band - bandShown;

  /// How much of the folder tabs is there, 0 to 1.
  Animation<double> get tabs => _tabs;

  /// How far the rows have risen with the band as the selection took the
  /// bar over.
  double get listShift => (ChatListHeaderMetrics.band - collapsed) * selection;

  @override
  void dispose() {
    _selection.dispose();
    _edit.dispose();
    _done.dispose();
    _shadow.dispose();
    _searchCell.dispose();
    _cells.dispose();
    _tabs.dispose();
    super.dispose();
  }
}

/// The header's bar: [leading] (a back or a close, [ChatListHeaderMetrics
/// .backExtent] wide) or room, [title], then [actions] ending
/// [ChatListHeaderMetrics.endInset] from the end, on the list's colour
/// from the screen's top through the status bar. [overlay] sits over the
/// end of the bar ("Done").
class ChatListHeaderBar extends StatelessWidget {
  /// A bar of [title].
  const ChatListHeaderBar({
    required this.title,
    this.leading,
    this.actions = const [],
    this.overlay,
    super.key,
  });

  /// The cell at the start.
  final Widget? leading;

  /// The title or the selection's count.
  final Widget title;

  /// The cells at the end.
  final List<Widget> actions;

  /// What sits over the bar's end, [ChatListHeaderMetrics.doneEnd] in.
  final Widget? overlay;

  /// The bar's words at [size], medium, in the text colour.
  static TextStyle titleStyleOf(BuildContext context, double size) =>
      ChromeTypography.of(context).copyWith(
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: ChromeThemeScope.paletteOf(context).onSurface,
      );

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top),
    child: SizedBox(
      height: ChatListHeaderMetrics.barHeightOf(context),
      child: Stack(
        children: [
          Positioned.fill(
            child: Row(
              children: [
                if (leading case final leading?)
                  SizedBox(
                    width: ChatListHeaderMetrics.backExtent,
                    child: leading,
                  ),
                const SizedBox(width: ChatListHeaderMetrics.titleStart),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: title,
                  ),
                ),
                ...actions,
                const SizedBox(width: ChatListHeaderMetrics.endInset),
              ],
            ),
          ),
          if (overlay case final overlay?)
            PositionedDirectional(
              top: 0,
              bottom: 0,
              end: ChatListHeaderMetrics.doneEnd,
              child: overlay,
            ),
        ],
      ),
    ),
  );
}

/// One icon cell of the bar: [icon] in a [ChatListHeaderMetrics.cellExtent]
/// wide cell (or [extent]) with a round press ink, named [label] to
/// assistive technology. [shown] fades and scales it (from
/// [ChromeHeaderTiming.hiddenScale]); at 0 it leaves the bar.
class ChatListHeaderCell extends StatelessWidget {
  /// A cell that calls [onPressed].
  const ChatListHeaderCell({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.shown = 1,
    this.extent = ChatListHeaderMetrics.cellExtent,
    super.key,
  });

  /// What the cell is called to assistive technology.
  final String label;

  /// The glyph, [ChatListHeaderMetrics.iconSize] square.
  final Widget icon;

  /// Called on a tap; null leaves the cell inert.
  final VoidCallback? onPressed;

  /// How much of the cell shows, 0 to 1.
  final double shown;

  /// The cell's width.
  final double extent;

  @override
  Widget build(BuildContext context) {
    if (shown <= 0) return const SizedBox.shrink();
    final palette = ChromeThemeScope.paletteOf(context);
    final scale = lerpDouble(ChromeHeaderTiming.hiddenScale, 1, shown)!;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: shown,
        child: Transform.scale(
          scale: scale,
          child: ChromeInk(
            color: ChromeButtonInks.pressOf(palette),
            hoverColor: ChromeButtonInks.hoverOf(palette),
            circleRadius: ChatListHeaderMetrics.inkRadius,
            // A cell on its way out takes no taps.
            onTap: shown < 1 ? null : onPressed,
            child: SizedBox(
              width: extent,
              height: double.infinity,
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(
                    color: palette.onSurface,
                    size: ChatListHeaderMetrics.iconSize,
                  ),
                  child: SizedBox.square(
                    dimension: ChatListHeaderMetrics.iconSize,
                    child: icon,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The edit mode's "Done" on the bar: the word in capitals, 15 medium,
/// [ChatListHeaderMetrics.donePad] each side, faded by [opacity].
class ChatListHeaderDone extends StatelessWidget {
  /// "Done" calling [onPressed].
  const ChatListHeaderDone({
    required this.label,
    required this.onPressed,
    required this.opacity,
    super.key,
  });

  /// The word.
  final String label;

  /// Called on a tap.
  final VoidCallback onPressed;

  /// How much of it shows.
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return IgnorePointer(
      ignoring: opacity < 1,
      child: Opacity(
        opacity: opacity,
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: ChromeInk(
            color: ChromeButtonInks.pressOf(palette),
            hoverColor: ChromeButtonInks.hoverOf(palette),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ChatListHeaderMetrics.donePad,
              ),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  style: ChromeTypography.of(context).copyWith(
                    fontSize: ChatListHeaderMetrics.doneSize,
                    fontWeight: FontWeight.w500,
                    color: palette.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The search field in the band: a pill [ChatListHeaderMetrics.fieldHeight]
/// tall, filled with the text colour faintly, the search glyph and [hint]
/// in it. [onTap] opens a search; null leaves the field inert.
class ChatListSearchField extends StatelessWidget {
  /// The field reading [hint].
  const ChatListSearchField({required this.hint, this.onTap, super.key});

  /// The hint.
  final String hint;

  /// Opens a search.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final text = palette.onSurface;
    final fill = ChatListHeaderTokens.fieldFill(palette);
    const radius = BorderRadius.all(
      Radius.circular(ChatListHeaderMetrics.fieldHeight / 2),
    );
    return Semantics(
      textField: true,
      label: hint,
      excludeSemantics: true,
      child: ChromeInk(
        color: ChromeButtonInks.pressOf(palette),
        borderRadius: radius,
        onTap: onTap,
        behindChild: true,
        child: DecoratedBox(
          decoration: BoxDecoration(color: fill, borderRadius: radius),
          child: SizedBox(
            height: ChatListHeaderMetrics.fieldHeight,
            child: Row(
              children: [
                const SizedBox(width: ChatListHeaderMetrics.fieldGlyphStart),
                ChromeIcon(
                  ChromeIconId.search,
                  size: ChatListHeaderMetrics.iconSize,
                  color: text.withValues(alpha: 0.6),
                ),
                const SizedBox(
                  width:
                      ChatListHeaderMetrics.fieldTextStart -
                      ChatListHeaderMetrics.fieldGlyphStart -
                      ChatListHeaderMetrics.iconSize,
                ),
                Expanded(
                  child: Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ChromeTypography.of(context).copyWith(
                      fontSize: ChatListHeaderMetrics.fieldTextSize,
                      color: text.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
