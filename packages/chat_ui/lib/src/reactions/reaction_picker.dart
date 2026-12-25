import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatMessageMenuPicker,
        ChatMessageMenuPickerPhase,
        ChatMessageMenuReturn,
        ChatMessageMenuStripSlots,
        ChatMessageMenuPresentation;
import 'package:chat_ui/src/reactions/reaction_flight.dart';
import 'package:chat_ui/src/reactions/reaction_picker_frame.dart';
import 'package:chat_ui/src/reactions/reaction_picker_layout.dart';
import 'package:chat_ui/src/reactions/reaction_picker_policy.dart';
import 'package:chat_ui/src/reactions/reaction_strip_picture.dart';
import 'package:chat_ui/src/reactions/reaction_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:panel_catalog/panel_catalog.dart' show CatalogLeafScale;
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_shell/panel_shell.dart';

/// The **full reaction picker** a message menu's strip expands into: a search
/// field, the strip's reactions first, the rest of them under a title, then
/// the host's packs of custom emoji with a tab for each over it all.
///
/// The strip's own pictures go to the first cells while the picker opens out
/// of the strip, and back as it closes into it; the control that opened it
/// goes with its end and fades. A picker whose first cells are scrolled away
/// closes from where it is: its grid stays, cut by the shrinking surface, and
/// fades out as the strip's pictures fade in. A press on a cell is the
/// menu's result, with where the picture was, so the host's flight starts
/// there; the picker fades with the menu, the cell left empty while its
/// picture is on its way ([flight]). A press on a reaction [resultOf] denies
/// goes to [onDenied] and leaves the picker open.
///
/// It is the panels' catalogue page with a policy of its own
/// ([ReactionPickerPolicy]), placed and timed by [ReactionPickerLayout] for
/// the menu's presentation, or by the host's [layout].
///
/// ## The keyboard
///
/// The picker keeps its size and moves up over the keyboard. A host that
/// hears of the keyboard frame by frame gives [keyboard], and the picker goes
/// with it; without it the picker takes the view's insets, and moves to them.
///
/// Return it from the menu's `pickerBuilder`: it
/// fills the screen it is given, and what it does not cover lets a press
/// through.
class ReactionPicker extends StatefulWidget {
  /// The picker of [session] over [reactions].
  const ReactionPicker({
    required this.session,
    required this.reactions,
    required this.set,
    required this.assets,
    this.flat = false,
    this.packs,
    this.search,
    this.chosen = const {},
    this.resultOf,
    this.onDenied,
    this.flight,
    this.contextMenuBuilder,
    this.keyboard,
    this.layout,
    super.key,
  });

  /// The menu's session, which holds where the strip was.
  final ChatMessageMenuPicker session;

  /// The reactions in the strip's order. Read once, as the picker opens.
  final List<Reaction> reactions;

  /// What they are drawn with, and what a search finds among.
  final ReactionSet set;

  /// The host's content.
  final ContentAssetScope assets;

  /// Whether the chat has a list of its own, shown as one grid with no search
  /// field and no packs.
  final bool flat;

  /// The host's packs of custom emoji. Theirs to dispose.
  final CollectionSource? packs;

  /// The host's search of emoji, narrowed here to what can be a reaction; one
  /// no other surface asks. Null for no search field. Theirs to dispose.
  final SearchSource? search;

  /// The user's own reactions of the message.
  final Set<Reaction> chosen;

  /// What choosing a reaction on the message would do now: the host's
  /// [ReactionTap], the same that decides a press on a chip. A cell it denies
  /// is locked. Null denies nothing.
  final ReactionTapResult Function(Reaction reaction)? resultOf;

  /// Called for a press on a reaction [resultOf] denies, with why.
  final ValueChanged<ReactionDenial>? onDenied;

  /// The chat's flight.
  final ReactionFlight? flight;

  /// The context menu of the search field's text.
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  /// How far the keyboard reaches up from the screen's end, on every frame of
  /// its way; null takes the view's insets.
  final ValueListenable<double>? keyboard;

  /// The measures; null for those of the `ReactionStyleScope` above it.
  final ReactionPickerLayout? layout;

  /// How long after a press another is dropped.
  static const Duration guardWindow = Duration(milliseconds: 300);

  @override
  State<ReactionPicker> createState() => _ReactionPickerState();
}

class _ReactionPickerState extends State<ReactionPicker>
    with TickerProviderStateMixin {
  late final ReactionPickerLayout _layout;

  // Whether there are packs to have tabs. Read once: the picker keeps its
  // place while it is open.
  late final bool _tabs = switch (widget.packs) {
    final packs? when !widget.flat => packs.collections.value.isNotEmpty,
    _ => false,
  };
  late final ReactionCollections _collections = widget.flat
      ? ReactionCollections.flat(reactions: widget.reactions)
      : ReactionCollections(reactions: widget.reactions, packs: widget.packs);
  late final ReactionSearch? _search = switch (widget.search) {
    final search? when !widget.flat => ReactionSearch(
      search,
      set: widget.set.order,
      packs: widget.packs,
    ),
    _ => null,
  };
  late final StandalonePanelPage _page = StandalonePanelPage(
    id: 'reactions',
    capabilities: ReactionPickerPolicy.capabilitiesOf(search: _search != null),
  );
  late final StreamSubscription<PanelEvent> _$events;
  late final VoidCallback _$back;

  // 0 in the strip, 1 open.
  late final AnimationController _open = AnimationController(vsync: this);
  Curve _curve = Curves.linear;

  // Runs from the press until the last cell is in; its cells ask it how large
  // they are. Null for a page that fades in as a whole.
  late final AnimationController _cells = AnimationController(vsync: this);
  late final _Cells? _cascade = switch (_layout.cascade) {
    _? => _Cells(_cells, delay: _layout.delay, layout: _layout),
    null => null,
  };

  // Whether the cells come in one by one now: on the way out they do not.
  bool _cascades = false;

  // 1 while it shows, 0 gone with the menu.
  late final AnimationController _shown = AnimationController(
    vsync: this,
    value: 1,
    duration: _layout.fade,
  );

  // Runs while a press is dropped.
  Timer? _$guard;

  // The strip's pictures are drawn over the cells they go to, not in them.
  bool _moving = true;

  // Where they go from, or back to: a strip that was pulled is let back.
  late ChatMessageMenuStripSlots _from = widget.session.origin;
  Reaction? _flown;
  ReactionPickerPolicy? _policy;
  bool _started = false;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _$events = _page.events.listen(_onEvent);
    _$back = widget.session.answerBack(_page.handleBack);
    widget.session.addListener(_onPhase);
    widget.flight?.addListener(_onFlight);
    _open.addListener(_onProgress);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
    _layout =
        widget.layout ??
        ReactionStyleScope.of(context).pickerOf(widget.session.presentation);
    unawaited(_enter());
  }

  @override
  void didUpdateWidget(ReactionPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.flight, widget.flight)) {
      oldWidget.flight?.removeListener(_onFlight);
      widget.flight?.addListener(_onFlight);
    }
    _policy = null;
  }

  @override
  void dispose() {
    widget.flight?.removeListener(_onFlight);
    widget.session.removeListener(_onPhase);
    _$back();
    _$guard?.cancel();
    unawaited(_$events.cancel());
    _open.dispose();
    _cells.dispose();
    _shown.dispose();
    _page.dispose();
    _search?.dispose();
    _collections.dispose();
    super.dispose();
  }

  double get _progress => _curve.transform(_open.value);

  void _onProgress() => widget.session.progress.value = _progress;

  // Plays the open to [to] after [delay]; false when something took over.
  Future<bool> _play({
    required double to,
    required Duration delay,
    required Duration duration,
    required Curve curve,
  }) async {
    if (_still) {
      // The menu that opened it is still in its build.
      await Future<void>.value();
      if (!mounted) return false;
      _curve = Curves.linear;
      _open.value = to;
      return true;
    }
    final total = delay + duration;
    final wait = Interval(
      delay.inMicroseconds / total.inMicroseconds,
      1,
      curve: curve,
    );
    _curve = to == 1 ? wait : wait.flipped;
    try {
      await _open.animateTo(to, duration: total);
    } on TickerCanceled {
      return false;
    }
    return mounted;
  }

  Future<void> _enter() async {
    if (_cascade case final cascade?) {
      _cascades = true;
      if (_still) {
        _cells.value = 1;
      } else {
        _cells
          ..duration = cascade.length
          ..forward().ignore();
      }
    }
    final done = await _play(
      to: 1,
      delay: _layout.delay,
      duration: _layout.open,
      curve: _layout.openCurve,
    );
    if (!done || !widget.session.phase.isStaying) return;
    widget.session.entered();
    setState(() => _moving = false);
  }

  void _onPhase() {
    switch (widget.session.phase) {
      case ChatMessageMenuPickerPhase.toStrip:
        unawaited(_leaveToStrip());
      case ChatMessageMenuPickerPhase.withMenu:
        unawaited(_leaveWithMenu());
      case ChatMessageMenuPickerPhase.entering:
      case ChatMessageMenuPickerPhase.open:
      case ChatMessageMenuPickerPhase.hidden:
        break;
    }
  }

  Future<void> _leaveToStrip() async {
    // It closes from what it shows: the grid stays where it is scrolled to, and
    // a search's results stay.
    _page.releaseSearchFocus();
    _cells.value = 1;
    setState(() {
      _moving = true;
      _cascades = false;
      _from = widget.session.origin.atRest;
    });
    final done = await _play(
      to: 0,
      delay: _layout.closeDelay,
      duration: _layout.close,
      curve: _layout.closeCurve,
    );
    if (done && widget.session.phase == ChatMessageMenuPickerPhase.toStrip) {
      widget.session.hidden(
        returned: ChatMessageMenuReturn(
          reactions: _from.slots.keys.toSet(),
          decoded: _pictureSide,
        ),
      );
    }
  }

  // The page's scroll. While a search's results are over the grid, the grid is
  // where browsing left it.
  CatalogPageController get _scrolls => _page.host.controllers.obtain(
    _page.host.pageId,
    CatalogPageController.new,
  );

  Future<void> _leaveWithMenu() async {
    _page.releaseSearchFocus();
    if (_still) {
      _shown.value = 0;
    } else {
      try {
        await _shown.reverse();
      } on TickerCanceled {
        return;
      }
    }
    if (mounted) widget.session.hidden();
  }

  void _onFlight() {
    final out = switch (_flown) {
      final flown? => widget.flight?.isOut(flown) ?? false,
      null => false,
    };
    if (out != _out) setState(() => _out = out);
  }

  bool _out = false;

  void _onEvent(PanelEvent event) {
    if (event case ContentPicked(:final key, :final source, :final bounds)) {
      _onPick(Reaction.ofKey(key), source, bounds);
    }
  }

  void _onPick(Reaction reaction, PickSource source, Rect? cell) {
    final session = widget.session;
    if (session.phase != ChatMessageMenuPickerPhase.open) return;
    if (_$guard?.isActive ?? false) return;
    _$guard = Timer(ReactionPicker.guardWindow, () {});
    if (_policy?.denialOf(reaction) case final denial?) {
      widget.onDenied?.call(denial);
      return;
    }
    _flown = reaction;
    session.choose(
      reaction,
      Rect.fromCenter(
        center: (cell ?? session.origin.strip).center,
        width: _pictureSide,
        height: _pictureSide,
      ),
      source: source,
    );
  }

  double _pictureSide = 0;

  ReactionPickerPolicy _policyFor(double width, ReactionStrings words) {
    final away = {if (_out) ?_flown};
    final inStrip = {if (_moving) ..._from.slots.keys};
    final known = _policy;
    // A new policy lays every section out again.
    if (known != null &&
        known.width == width &&
        identical(known.words, words) &&
        setEquals(known.away, away) &&
        setEquals(known.inStrip, inStrip)) {
      return known;
    }
    return _policy = ReactionPickerPolicy(
      set: widget.set,
      words: words,
      layout: _layout,
      width: width,
      assets: widget.assets,
      tabs: _tabs,
      search: _search != null,
      chosen: widget.chosen,
      away: away,
      inStrip: inStrip,
      resultOf: widget.resultOf,
      tabScale: _cascade?.tabs,
    );
  }

  @override
  Widget build(BuildContext context) {
    final words = ChromeStringsScope.of(context).reaction;
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.viewPaddingOf(context);
    final direction = Directionality.of(context);
    ReactionPickerRoom roomOver(double keyboard) => ReactionPickerRoom(
      strip: _from.strip,
      screen: screen,
      padding: padding,
      keyboard: keyboard,
      count: widget.reactions.length,
      field: _search != null,
      packs: _tabs,
      direction: direction,
    );
    ReactionPickerPath pathTo(Rect? open) {
      final CatalogPageController(:catalog, :browseOffset) = _scrolls;
      return ReactionPickerPath(
        layout: _layout,
        room: roomOver(0),
        from: _from,
        reactions: widget.reactions,
        chosen: widget.chosen,
        scroll: browseOffset ?? catalog.offset,
        results: browseOffset != null,
        open: open,
      );
    }

    final rest = pathTo(null);
    final width = rest.open.width;
    _pictureSide = _layout.pictureSideIn(width);
    _cascade?.goes(rest);
    final page = PanelArrangementScope(
      arrangement: switch (widget.session.presentation) {
        ChatMessageMenuPresentation.sheet => PanelArrangement.touch,
        ChatMessageMenuPresentation.popup => PanelArrangement.pointer,
      },
      child: PanelBackgroundScope(
        color: const Color(0x00000000),
        child: _page.fieldScope(
          contextMenuBuilder: widget.contextMenuBuilder,
          metrics: _layout.field,
          child: CatalogPage(
            host: _page.host,
            source: _collections,
            searchSource: _search,
            assets: widget.assets,
            searchDebounce: _layout.searchDelay,
            leafScale: _cascade,
            policy: _policyFor(width, words),
            padding: roomOver(0).flat
                ? EdgeInsets.symmetric(vertical: _layout.flatPadding)
                : EdgeInsets.only(
                    top: _layout.gridTop,
                    bottom: _layout.bottomPadding,
                  ),
          ),
        ),
      ),
    );
    Widget at(Rect open, Widget? page) => AnimatedBuilder(
      animation: Listenable.merge([_open, _shown]),
      child: page,
      // The grid's scroll is read on every frame: a fling goes on as it
      // closes.
      builder: (context, page) => _picker(
        context,
        open,
        pathTo(open).at(_progress, cascades: _cascades),
        page!,
      ),
    );

    return ChromeTextRoot(
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: words.picker,
        child: switch (widget.keyboard) {
          final keyboard? => ValueListenableBuilder(
            valueListenable: keyboard,
            child: page,
            builder: (context, height, page) =>
                at(_layout.rectIn(roomOver(height)), page),
          ),
          null => TweenAnimationBuilder<Rect?>(
            tween: RectTween(
              end: _layout.rectIn(
                roomOver(MediaQuery.viewInsetsOf(context).bottom),
              ),
            ),
            duration: _still ? Duration.zero : _layout.keyboardMove,
            curve: Curves.ease,
            child: page,
            builder: (context, open, page) => at(open!, page),
          ),
        },
      ),
    );
  }

  // Draws what [frame] says.
  Widget _picker(
    BuildContext context,
    Rect open,
    ReactionPickerFrame frame,
    Widget page,
  ) {
    final now = frame.surface;
    final pivot = frame.pagePivot - open.topLeft;
    return Stack(
      children: [
        Positioned.fromRect(
          rect: now,
          child: _Surface(
            presentation: widget.session.presentation,
            opacity: _shown.value,
            radius: frame.radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Under the page: one that is scrolled fades over them.
                if (_moving) _pictures(frame),
                // Laid out as it is when open: only what shows of it grows.
                OverflowBox(
                  key: const ValueKey('page'),
                  alignment: Alignment.topLeft,
                  minWidth: open.width,
                  maxWidth: open.width,
                  minHeight: open.height,
                  maxHeight: open.height,
                  child: Transform(
                    transform:
                        Matrix4.translationValues(
                            open.left -
                                now.left +
                                frame.pageOffset.dx +
                                pivot.dx,
                            open.top - now.top + frame.pageOffset.dy + pivot.dy,
                            0,
                          )
                          ..scaleByDouble(
                            frame.pageScale,
                            frame.pageScale,
                            1,
                            1,
                          )
                          ..translateByDouble(-pivot.dx, -pivot.dy, 0, 1),
                    child: Opacity(opacity: frame.pageAlpha, child: page),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // The strip's pictures and its control where [frame] has them, in the
  // surface.
  Widget _pictures(ReactionPickerFrame frame) {
    final corner = frame.surface.topLeft;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: ClipRect(
          clipper: _Under(frame.picturesTop - corner.dy),
          child: Stack(
            children: [
              for (final MapEntry(key: reaction, value: picture)
                  in frame.pictures.entries)
                if (picture.alpha > 0)
                  _Travelling(
                    key: ValueKey(reaction),
                    picture: picture,
                    corner: corner,
                    child: ReactionStripPicture(
                      reaction: reaction,
                      set: widget.set,
                      // The cell's own size: the two are one piece of content,
                      // which goes on where it is as the cell takes over.
                      extent: _pictureSide,
                      loops: true,
                    ),
                  ),
              if ((frame.control, _from.control) case (
                (:final rect, :final pull, :final scale, :final alpha),
                (slot: _, pull: _, :final picture),
              ) when alpha > 0)
                Positioned.fromRect(
                  rect: rect.shift(-corner),
                  child: Opacity(
                    opacity: alpha,
                    child: Transform.scale(
                      scale: scale,
                      child: Builder(
                        builder: (context) => picture(context, pull),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How large the picker's cells and its packs' tabs are as it opens: the
/// [ReactionPickerCascade] on a clock.
///
/// The clock runs from the press; the opening starts [delay] after it.
class _Cells extends Animation<double>
    with AnimationWithParentMixin<double>
    implements CatalogLeafScale {
  _Cells(this.parent, {required this.delay, required this.layout});

  @override
  final AnimationController parent;
  final Duration delay;
  final ReactionPickerLayout layout;

  ReactionPickerCascade? _cascade;
  Rect _strip = Rect.zero;

  /// The tabs' size: they are one row, in the middle of theirs.
  Animation<double> get tabs => this;

  /// How long the clock runs.
  Duration get length =>
      delay + layout.open + (layout.cascade ?? Duration.zero);

  /// Takes the way the picker opens on.
  void goes(ReactionPickerPath path) {
    if (parent.isCompleted) return;
    if (_cascade?.path.open == path.open && _strip == path.from.strip) return;
    _strip = path.from.strip;
    _cascade = ReactionPickerCascade(path);
  }

  double _at(double Function(Rect open) middle) => switch (_cascade) {
    _ when parent.isCompleted => 1,
    final cascade? => cascade.scaleAt(
      middle(cascade.path.open),
      length * parent.value - delay,
    ),
    null => 0,
  };

  @override
  double get value => _at((open) => open.top + layout.tabsExtent / 2);

  @override
  double scaleAt(Rect cell) => _at((open) => open.top + cell.center.dy);
}

/// Everything under [top].
class _Under extends CustomClipper<Rect> {
  const _Under(this.top);

  final double top;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, top, size.width, size.height);

  @override
  bool shouldReclip(_Under oldClipper) => oldClipper.top != top;
}

/// A picture of the strip where a frame has it, over its mark.
class _Travelling extends StatelessWidget {
  const _Travelling({
    required this.picture,
    required this.corner,
    required this.child,
    super.key,
  });

  final ReactionPickerPicture picture;

  /// The corner of the surface it is drawn in.
  final Offset corner;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final (:rect, :alpha, :mark, :markRadius) = picture;
    final box = mark ?? rect;
    return Positioned.fromRect(
      rect: box.shift(-corner),
      child: Opacity(
        opacity: alpha,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: switch (mark) {
              _? => ChromeCatalogTheme.pressInkOf(
                ChromeThemeScope.paletteOf(context),
              ),
              null => null,
            },
            borderRadius: BorderRadius.circular(markRadius),
          ),
          child: Padding(
            padding: EdgeInsets.all(math.max(0, (box.width - rect.width) / 2)),
            child: FittedBox(child: child),
          ),
        ),
      ),
    );
  }
}

/// The picker's surface: a phone's menu glass, a desktop's menu card.
class _Surface extends StatelessWidget {
  const _Surface({
    required this.presentation,
    required this.opacity,
    required this.radius,
    required this.child,
  });

  final ChatMessageMenuPresentation presentation;
  final double opacity;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Nothing under the picker takes a press on it.
    final body = Listener(behavior: HitTestBehavior.opaque, child: child);
    switch (presentation) {
      case ChatMessageMenuPresentation.sheet:
        return GlassSurface(
          material: GlassMaterial.menu,
          cornerRadius: radius,
          opacity: opacity,
          child: body,
        );
      case ChatMessageMenuPresentation.popup:
        final tokens = ChromeThemeScope.pointerMenuOf(context);
        final corners = BorderRadius.circular(radius);
        return Opacity(
          opacity: opacity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: corners,
              color: tokens.background,
              boxShadow: [
                BoxShadow(
                  color: tokens.shadow.withValues(
                    alpha: tokens.shadow.a * PointerMenuMetrics.shadowOpacity,
                  ),
                  blurRadius: PointerMenuMetrics.shadowBlur,
                  offset: PointerMenuMetrics.shadowOffset,
                ),
              ],
            ),
            child: ClipRRect(borderRadius: corners, child: body),
          ),
        );
    }
  }
}
