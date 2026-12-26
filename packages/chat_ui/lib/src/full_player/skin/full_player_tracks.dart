import 'dart:math' as math;

import 'package:chat_ui/src/full_player/full_player_state.dart';
import 'package:chat_ui/src/full_player/skin/full_player_art.dart';
import 'package:chat_ui/src/full_player/skin/full_player_buttons.dart';
import 'package:chat_ui/src/full_player/skin/full_player_slots.dart';
import 'package:chat_ui/src/full_player/skin/full_player_specs.dart';
import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_text_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart'
    show PlaybackEnd, PlaybackItem, PlaybackItemKey, PlaybackSide;

/// The place of the full player's list: it opens with the track that plays in
/// view and holds still as rows come and go around it.
///
/// Every row is as tall as the next, so a place is counted, never measured.
final class FullPlayerScroll {
  ScrollController? _controller;
  FullPlayerList? _list;
  double _first = 0;
  double _lead = 0;
  double _extent = 0;

  /// The controller of the list, once it was laid out.
  ScrollController? get controller => _controller;

  /// How far the first thing in the list is under its upper edge; less than
  /// zero once it was scrolled past it.
  double get top => _lead - _pixels;

  double get _pixels => switch (_controller) {
    final controller? when controller.hasClients => controller.offset,
    final controller? => controller.initialScrollOffset,
    _ => 0,
  };

  /// Takes the [list] as it is about to be shown, with [lead] over it in a
  /// view of [viewport], and moves to where it is to stand.
  ScrollController lay(
    FullPlayerList list, {
    required PlaybackItem item,
    required FullPlayerRowSpec row,
    required double lead,
    required double viewport,
  }) {
    final old = _list;
    final oldFirst = _first;
    final first = lead + (list.above == PlaybackSide.end ? 0 : row.endExtent);
    final extent = row.extent;
    final isSame =
        old != null &&
        identical(old.rows, list.rows) &&
        first == oldFirst &&
        extent == _extent;
    double revealed() {
      final at = list.rows.indexWhere((one) => one.key == item.key);
      final last = math.max<double>(
        0,
        first +
            list.rows.length * extent +
            (list.below == PlaybackSide.end ? 0 : row.endExtent) -
            viewport,
      );
      if (at < 0) return 0;
      final top = first + at * extent;
      final hidden = math.max<double>(0, top + extent - viewport);
      return math.min(math.min(hidden, top), last);
    }

    final controller = _controller;
    if (controller == null || (old == null && !controller.hasClients)) {
      controller?.dispose();
      _controller = ScrollController(initialScrollOffset: revealed());
    } else if (old == null) {
      controller.position.correctPixels(revealed());
    } else if (!isSame && controller.hasClients) {
      final position = controller.position;
      if (old.query != list.query) {
        position.correctPixels(list.query.isEmpty ? revealed() : 0);
      } else if (_isTurned(old.rows, list.rows)) {
        position.correctPixels(revealed());
      } else if (_kept(old, list, row, oldFirst, first) case final pixels?) {
        position.correctPixels(math.max(0, pixels));
      }
    }
    if (old == null) _opened = _pixels;
    _list = list;
    _first = first;
    _lead = lead;
    _extent = extent;
    return _controller!;
  }

  /// Where the first row in view stays in its place.
  double? _kept(
    FullPlayerList old,
    FullPlayerList list,
    FullPlayerRowSpec row,
    double oldFirst,
    double first,
  ) {
    if (old.rows.isEmpty) return null;
    final from = ((_pixels - oldFirst) / _extent).floor().clamp(
      0,
      old.rows.length - 1,
    );
    for (var at = from; at < old.rows.length; at++) {
      final now = list.rows.indexWhere((one) => one.key == old.rows[at].key);
      if (now < 0) continue;
      return _pixels + (first + now * row.extent) - (oldFirst + at * _extent);
    }
    return null;
  }

  static bool _isTurned(List<PlaybackItem> old, List<PlaybackItem> rows) {
    if (old.length < 2 || rows.length < 2) return false;
    int at(PlaybackItemKey key) => rows.indexWhere((one) => one.key == key);
    final (first, last) = (at(old.first.key), at(old.last.key));
    return first >= 0 && last >= 0 && first > last;
  }

  /// Tells [view]'s player which rows are in view.
  void tell(FullPlayerView view) {
    final (controller, list) = (_controller, _list);
    if (controller == null || list == null || !controller.hasClients) return;
    if (_extent <= 0 || !controller.position.hasViewportDimension) return;
    final from = _pixels - _first;
    view.full.showRows(
      (from / _extent).floor(),
      ((from + controller.position.viewportDimension) / _extent).ceil() - 1,
    );
  }

  /// Whether nobody has scrolled it since it opened.
  bool get isFresh => _pixels == _opened;
  double _opened = 0;

  /// Forgets the place: the list opens anew.
  void reset() => _list = null;

  /// Lets the controller go.
  void dispose() => _controller?.dispose();
}

/// The full player's list.
class FullPlayerTracks extends StatefulWidget {
  /// The [list] of [view] at the place of [scroll].
  const FullPlayerTracks({
    required this.view,
    required this.list,
    required this.scroll,
    required this.lead,
    this.slots = const FullPlayerSlots(),
    this.physics,
    super.key,
  });

  /// What it is of.
  final FullPlayerView view;

  /// Its rows.
  final FullPlayerList list;

  /// Its place, which has laid the [list] out.
  final FullPlayerScroll scroll;

  /// The room over its first row.
  final double lead;

  /// The rows the host draws.
  final FullPlayerSlots slots;

  /// How it is scrolled.
  final ScrollPhysics? physics;

  @override
  State<FullPlayerTracks> createState() => _FullPlayerTracksState();
}

class _FullPlayerTracksState extends State<FullPlayerTracks> {
  ScrollController? _heard;

  void _hear() {
    final controller = widget.scroll.controller;
    if (controller == _heard) return;
    _heard?.removeListener(_tell);
    _heard = controller?..addListener(_tell);
  }

  bool _isAsked = false;

  void _tell() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      return _tellLater();
    }
    widget.scroll.tell(widget.view);
  }

  void _tellLater() {
    if (_isAsked) return;
    _isAsked = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _isAsked = false;
      if (mounted) widget.scroll.tell(widget.view);
    });
  }

  @override
  void dispose() {
    _heard?.removeListener(_tell);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _hear();
    _tellLater();
    final FullPlayerTracks(:view, :list, :slots, :scroll) = widget;
    final spec = view.style.row;
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    Widget end(PlaybackEnd end, PlaybackSide side) => SliverToBoxAdapter(
      child: SizedBox(height: spec.endExtent, child: _end(context, end, side)),
    );
    final rows = SliverMainAxisGroup(
      slivers: [
        if (list.above != PlaybackSide.end) end(PlaybackEnd.newest, list.above),
        SliverFixedExtentList.builder(
          itemExtent: spec.extent,
          itemCount: list.rows.length,
          findChildIndexCallback: (key) {
            final at = list.rows.indexWhere(
              (item) => ValueKey(item.key) == key,
            );
            return at < 0 ? null : at;
          },
          itemBuilder: (context, index) {
            final item = list.rows[index];
            return FullPlayerRow(
              key: ValueKey(item.key),
              view: view,
              item: item,
              query: list.query,
              hasDivider:
                  index + 1 < list.rows.length ||
                  list.below != PlaybackSide.end,
              slots: slots,
            );
          },
        ),
        if (list.below != PlaybackSide.end) end(PlaybackEnd.oldest, list.below),
      ],
    );
    return CustomScrollView(
      controller: scroll.controller,
      physics: widget.physics,
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: widget.lead)),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: spec.inset),
          sliver: spec.blockRadius <= 0
              ? rows
              : DecoratedSliver(
                  decoration: BoxDecoration(
                    color: tokens.ground,
                    borderRadius: BorderRadius.circular(spec.blockRadius),
                  ),
                  sliver: rows,
                ),
        ),
      ],
    );
  }

  Widget _end(BuildContext context, PlaybackEnd end, PlaybackSide side) {
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final strings = ChromeStringsScope.fullPlayerOf(context);
    final spec = widget.view.style.row;
    final Widget stock;
    if (side == PlaybackSide.failed) {
      final face = ChromeTypography.of(
        context,
      ).copyWith(fontSize: spec.secondSize);
      stock = Semantics(
        button: true,
        child: ChromeInk(
          color: tokens.ink,
          hoverColor: tokens.ink,
          onTap: widget.view.full.retry,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                strings.listFailed,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: face.copyWith(color: tokens.second),
              ),
              Text(
                strings.retryList,
                maxLines: 1,
                style: face.copyWith(
                  color: tokens.active,
                  fontWeight: spec.titleWeight,
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      stock = Center(child: ChromeSpinner(extent: spec.cover * 0.6));
    }
    return widget.slots.end?.call(context, widget.view, end, stock) ?? stock;
  }
}

/// A row of the full player's list: a press plays its track, a hold or a
/// secondary click opens the menu of what can be done with it.
class FullPlayerRow extends StatefulWidget {
  /// The row of [item].
  const FullPlayerRow({
    required this.view,
    required this.item,
    this.query = '',
    this.hasDivider = true,
    this.slots = const FullPlayerSlots(),
    super.key,
  });

  /// What it is of.
  final FullPlayerView view;

  /// Its track.
  final PlaybackItem item;

  /// What the list was searched for: where a line has it, it is marked.
  final String query;

  /// Whether another row follows.
  final bool hasDivider;

  /// The parts the host draws.
  final FullPlayerSlots slots;

  @override
  State<FullPlayerRow> createState() => _FullPlayerRowState();
}

class _FullPlayerRowState extends State<FullPlayerRow> {
  final GlobalKey<FullPlayerActionsState> _menu = GlobalKey();
  late var _facts = widget.view.full.factsOf(widget.item);
  bool _isOver = false;

  @override
  void didUpdateWidget(FullPlayerRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item != widget.item ||
        oldWidget.view.full != widget.view.full) {
      _facts = widget.view.full.factsOf(widget.item);
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _facts,
    builder: (context, facts, _) {
      final stock = _stock(context, facts);
      return widget.slots.row?.call(context, widget.view, widget.item, stock) ??
          stock;
    },
  );

  Widget _stock(BuildContext context, PlayerBarFacts? facts) {
    final FullPlayerView(:full, :shown, :style) = widget.view;
    final item = widget.item;
    final spec = style.row;
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final isNow = shown.item.key == item.key;
    final lines = full.policy.text
        .textOf(item.kind, facts ?? const PlayerBarFacts())
        .lines;
    String say(int index) {
      if (index >= lines.length) {
        // One line has the name and the performer: the length is under it.
        return switch (item.duration) {
          final length? => ChromeStringsScope.mediaOf(context).duration(length),
          _ => '',
        };
      }
      return PlayerBarWords.of(
        lines[index],
        (word) => word.say(
          ChromeStringsScope.playerOf(context),
          now: DateTime.now(),
          use24h: MediaQuery.alwaysUse24HourFormatOf(context),
          time: '',
        ),
      ).text;
    }

    final face = ChromeTypography.of(context);
    final title = say(0);
    final second = say(1);
    final hasMore =
        spec.more > 0 &&
        (full.policy.actions.isNotEmpty || widget.slots.actionEntries != null);
    final end = hasMore ? spec.more + spec.moreEnd : spec.end;
    Widget line(String text, double top, TextStyle style) =>
        PositionedDirectional(
          start: spec.start,
          end: end,
          top: top,
          child: Text.rich(
            FullPlayerMarks.span(text, widget.query, style, tokens.match),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        );

    final press = MergeSemantics(
      child: Semantics(
        button: true,
        selected: isNow,
        label: [title, if (second.isNotEmpty) second].join(', '),
        child: MouseRegion(
          onEnter: (_) => setState(() => _isOver = true),
          onExit: (_) => setState(() => _isOver = false),
          child: GestureDetector(
            onLongPress: () => _menu.currentState?.open(),
            onSecondaryTap: () => _menu.currentState?.open(),
            child: ChromeInk(
              color: tokens.ink,
              hoverColor: tokens.ink,
              onTap: () => full.play(item),
              child: ExcludeSemantics(
                child: Stack(
                  children: [
                    PositionedDirectional(
                      start: spec.coverInset,
                      top: (spec.extent - spec.cover) / 2,
                      child: _art(facts, tokens, isNow: isNow),
                    ),
                    line(
                      title,
                      spec.titleTop,
                      face.copyWith(
                        fontSize: spec.titleSize,
                        fontWeight: spec.titleWeight,
                        color: tokens.title,
                      ),
                    ),
                    line(
                      second,
                      spec.secondTop,
                      face.copyWith(
                        fontSize: spec.secondSize,
                        color: tokens.second,
                      ),
                    ),
                    if ((spec.dividerStart, widget.hasDivider) case (
                      final start?,
                      true,
                    ))
                      PositionedDirectional(
                        start: start,
                        end: 0,
                        bottom: 0,
                        height: 1 / MediaQuery.devicePixelRatioOf(context),
                        child: ColoredBox(color: tokens.divider),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    FullPlayerActionsButton actions(double ink, {Widget? child}) =>
        FullPlayerActionsButton(
          key: _menu,
          view: widget.view,
          item: item,
          spec: FullPlayerButtonSpec(FullPlayerPart.actions, ink: ink),
          slots: widget.slots,
          isRow: true,
          child: child,
        );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: spec.maxScale,
      // The menu stands at the button, or at the row where there is none.
      child: !hasMore
          ? actions(0, child: press)
          : Stack(
              fit: StackFit.expand,
              children: [
                press,
                PositionedDirectional(
                  end: spec.moreEnd,
                  top: (spec.extent - spec.more) / 2,
                  width: spec.more,
                  height: spec.more,
                  child: actions(spec.more / 2 - 2),
                ),
              ],
            ),
    );
  }

  Widget _art(
    PlayerBarFacts? facts,
    FullPlayerTokens tokens, {
    required bool isNow,
  }) {
    final spec = widget.view.style.row;
    final hasGlyph = switch (spec.glyph) {
      FullPlayerRowGlyph.always => true,
      FullPlayerRowGlyph.playing => isNow || _isOver,
    };
    return FullPlayerArt(
      item: widget.item,
      facts: facts,
      extent: spec.cover,
      radius: spec.coverRadius,
      slot: widget.slots.art,
      glyph: hasGlyph ? 0 : 0.5,
      overlay: !hasGlyph
          ? null
          : (context, {required isCovered}) => ColoredBox(
              color: isCovered
                  ? tokens.coverShade
                  : tokens.coverShade.withValues(alpha: 0),
              child: Center(
                child: PlayerBarToggleGlyph(
                  phase: isNow
                      ? widget.view.shown.phase
                      : PlayerBarPhase.paused,
                  spec: spec.toggle,
                  color: tokens.onCover,
                ),
              ),
            ),
    );
  }
}

/// Marks what a search found in a line.
abstract final class FullPlayerMarks {
  /// [text] in [style], every place that has [query] in [mark].
  static TextSpan span(String text, String query, TextStyle style, Color mark) {
    final wanted = query.trim().toLowerCase();
    final low = text.toLowerCase();
    // A letter that grows as its case changes moves the places after it.
    if (wanted.isEmpty || low.length != text.length) {
      return TextSpan(text: text, style: style);
    }
    final spans = <TextSpan>[];
    var from = 0;
    while (true) {
      final at = low.indexOf(wanted, from);
      if (at < 0) break;
      if (at > from) spans.add(TextSpan(text: text.substring(from, at)));
      from = at + wanted.length;
      spans.add(
        TextSpan(
          text: text.substring(at, from),
          style: TextStyle(color: mark),
        ),
      );
    }
    if (from < text.length) spans.add(TextSpan(text: text.substring(from)));
    return TextSpan(style: style, children: spans);
  }
}
