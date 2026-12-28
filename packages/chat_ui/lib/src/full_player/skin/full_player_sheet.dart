import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:chat_ui/src/full_player/full_player_controller.dart';
import 'package:chat_ui/src/full_player/full_player_state.dart';
import 'package:chat_ui/src/full_player/skin/full_player_art.dart';
import 'package:chat_ui/src/full_player/skin/full_player_buttons.dart';
import 'package:chat_ui/src/full_player/skin/full_player_controls.dart';
import 'package:chat_ui/src/full_player/skin/full_player_frames.dart';
import 'package:chat_ui/src/full_player/skin/full_player_slots.dart';
import 'package:chat_ui/src/full_player/skin/full_player_specs.dart';
import 'package:chat_ui/src/full_player/skin/full_player_style.dart';
import 'package:chat_ui/src/full_player/skin/full_player_tracks.dart';
import 'package:chat_ui/src/route/own_route.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

/// The full player on a sheet: the list of its queue, pulled up to the top of
/// the screen by a scroll, over the block of controls.
///
/// It is the page of a sheet's route (`FullPlayerPresenter` pushes it) and
/// fills it. Back closes the large picture first, then the search, then the
/// sheet.
class FullPlayerSheet extends StatefulWidget {
  /// The sheet of [full] in [style].
  const FullPlayerSheet({
    required this.full,
    required this.style,
    this.slots = const FullPlayerSlots(),
    super.key,
  });

  /// Finds the sheet's surface.
  static const ValueKey<String> cardKey = ValueKey('full player card');

  /// Finds the bar at its top.
  static const ValueKey<String> headerKey = ValueKey('full player header');

  /// Finds the large picture.
  static const ValueKey<String> coverKey = ValueKey('full player cover');

  /// What it shows.
  final FullPlayerController full;

  /// How it looks.
  final FullPlayerStyle style;

  /// The parts the host draws.
  final FullPlayerSlots slots;

  @override
  State<FullPlayerSheet> createState() => _FullPlayerSheetState();
}

class _FullPlayerSheetState extends State<FullPlayerSheet>
    with TickerProviderStateMixin {
  final FullPlayerScroll _scroll = FullPlayerScroll();
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();

  /// How far the list has come in, 0 to 1.
  late final AnimationController _list = AnimationController(
    vsync: this,
    value: _shown?.list == null ? 0 : 1,
  );

  /// How much of the controls is out of sight, 0 to 1.
  late final AnimationController _away = AnimationController(vsync: this);

  /// How far the large picture is out of the small one, 0 to 1.
  late final AnimationController _large = AnimationController(vsync: this);
  late final Listenable _moves = Listenable.merge([_list, _place]);

  /// Tells that the list was scrolled: its controller comes with the first
  /// layout.
  final ValueNotifier<double> _place = ValueNotifier(0);
  ScrollController? _heard;

  /// The last track shown, which stays while the sheet leaves.
  late FullPlayerState$Open? _shown = switch (widget.full.value) {
    final FullPlayerState$Open shown => shown,
    FullPlayerState$Closed() => null,
  };

  /// The last list, which stays while it leaves.
  late FullPlayerList? _rows = _shown?.list;
  bool _isSearching = false;
  bool _isLeaving = false;
  Rect? _small;

  bool get _hidesControls =>
      _isSearching &&
      (_text.text.isNotEmpty || MediaQuery.viewInsetsOf(context).bottom > 0);

  @override
  void initState() {
    super.initState();
    widget.full.addListener(_onFull);
    _text.addListener(_onText);
    _large.addStatusListener((status) {
      if (status.isDismissed) setState(() => _small = null);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _moveAway();
  }

  @override
  void didUpdateWidget(FullPlayerSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.full == widget.full) return;
    oldWidget.full.removeListener(_onFull);
    widget.full.addListener(_onFull);
    _onFull();
  }

  @override
  void dispose() {
    widget.full.removeListener(_onFull);
    _heard?.removeListener(_onScroll);
    _scroll.dispose();
    _text.dispose();
    _focus.dispose();
    _list.dispose();
    _away.dispose();
    _large.dispose();
    _place.dispose();
    super.dispose();
  }

  // Where each motion leads. The player tells more than their beginnings, and
  // one started anew each time would never keep its time.
  final Map<AnimationController, double> _headed = {};

  void _run(AnimationController controller, MotionSpec motion, double to) {
    final headed = _headed[controller] ?? controller.value;
    _headed[controller] = to;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.value = to;
      return;
    }
    if (headed == to) return;
    final duration = ChromeMotionScope.of(context).speed.scale(motion.duration);
    unawaited(
      to < controller.value
          ? controller.animateBack(to, duration: duration, curve: motion.curve)
          : controller.animateTo(to, duration: duration, curve: motion.curve),
    );
  }

  void _onFull() {
    switch (widget.full.value) {
      case FullPlayerState$Closed():
        _leave();
      case final FullPlayerState$Open shown:
        final hadList = _shown?.list != null;
        setState(() {
          _shown = shown;
          if (shown.list case final list?) {
            if (!hadList && _list.value == 0) _scroll.reset();
            _rows = list;
          }
        });
        _run(_list, widget.style.sheet.listComes, shown.list == null ? 0 : 1);
    }
  }

  /// Takes the sheet's own route away, whatever lies over it.
  void _leave() {
    if (_isLeaving) return;
    _isLeaving = true;
    OwnRoute.leave(context);
  }

  final GlobalKey _bottomKey = GlobalKey();
  double? _bottomHeight;
  bool _isMeasuring = false;

  /// Takes the height of what is at the bottom once it was laid out.
  void _measureLater() {
    if (_isMeasuring) return;
    _isMeasuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isMeasuring = false;
      if (!mounted) return;
      final height = _bottomKey.currentContext?.size?.height;
      if (height == null || height == _bottomHeight) return;
      if (_scroll.isFresh && height != widget.style.controls.height) {
        _scroll.reset();
      }
      setState(() => _bottomHeight = height);
    });
  }

  void _onScroll() => _place.value = _heard!.hasClients ? _heard!.offset : 0;

  void _hear(ScrollController controller) {
    if (controller == _heard) return;
    _heard?.removeListener(_onScroll);
    _heard = controller..addListener(_onScroll);
  }

  // --- The search ---

  void _onText() {
    widget.full.search(_text.text);
    setState(() {});
    _moveAway();
  }

  void _moveAway() =>
      _run(_away, widget.style.sheet.listComes, _hidesControls ? 1 : 0);

  void _openSearch() {
    if (_isSearching) return;
    setState(() => _isSearching = true);
    _focus.requestFocus();
  }

  void _closeSearch() {
    _focus.unfocus();
    setState(() => _isSearching = false);
    _text.clear();
    _moveAway();
  }

  // --- The large picture ---

  void _showCover(Rect small) {
    if (_small != null) return;
    final box = context.findRenderObject()! as RenderBox;
    setState(() => _small = small.shift(-box.localToGlobal(Offset.zero)));
    _run(_large, widget.style.sheet.cover.motion, 1);
  }

  void _hideCover() => _run(_large, widget.style.sheet.cover.motion, 0);

  void _onBack(bool didPop, Object? _) {
    if (didPop) return;
    _small != null ? _hideCover() : _closeSearch();
  }

  /// A list let go with the sheet's top between its two places goes on up.
  bool _onScrollEnd(ScrollEndNotification end) {
    final header = widget.style.sheet.header;
    if (header == null || end.depth != 0 || end.dragDetails == null) {
      return false;
    }
    final top = _scroll.top;
    if (top <= header.rest || top >= widget.style.sheet.headGap) return false;
    final to = _heard!.offset + top - header.rest;
    if (to > _heard!.position.maxScrollExtent) return false;
    // Not while the scroll is still ending.
    scheduleMicrotask(() {
      if (!mounted || !_heard!.hasClients) return;
      unawaited(
        _heard!.animateTo(
          to,
          duration: ChromeMotionScope.of(
            context,
          ).speed.scale(widget.style.sheet.snap.duration),
          curve: widget.style.sheet.snap.curve,
        ),
      );
    });
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox();
    final view = FullPlayerView(
      full: widget.full,
      shown: shown,
      style: widget.style,
    );
    return PopScope(
      canPop: _small == null && !_isSearching,
      onPopInvokedWithResult: _onBack,
      child: LayoutBuilder(
        builder: (context, constraints) =>
            _page(context, view, constraints.biggest),
      ),
    );
  }

  Widget _page(BuildContext context, FullPlayerView view, Size size) {
    final spec = view.style.sheet;
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final insets = MediaQuery.paddingOf(context);
    final header = spec.header;
    final under = insets.top + (header?.height ?? spec.headGap);
    final bottom = NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _measureLater();
        return true;
      },
      child: SizeChangedLayoutNotifier(
        child: KeyedSubtree(
          key: _bottomKey,
          child: _bottom(context, view, insets.bottom),
        ),
      ),
    );
    // The host's own blocks are as tall as they are.
    final bottomHeight =
        _bottomHeight ?? view.style.controls.height + insets.bottom;
    _measureLater();
    final listHeight = math.max<double>(
      0,
      size.height - under - (_hidesControls ? 0 : bottomHeight),
    );
    final rows = _rows;
    var lead = listHeight;
    if (rows != null) {
      final row = view.style.row;
      lead = rows.query.isNotEmpty || _isSearching
          ? spec.searchGap
          : spec.rest.of(
              height: size.height - insets.vertical,
              viewport: listHeight,
              controls: bottomHeight - insets.bottom,
              rows: rows.rows.length,
              extent: row.extent,
            );
      _hear(
        _scroll.lay(
          rows,
          item: view.shown.item,
          row: row,
          lead: lead,
          viewport: listHeight,
        ),
      );
    }
    return AnimatedBuilder(
      animation: _moves,
      builder: (context, _) {
        // With no list the first row would be right over the controls.
        final fall = rows == null
            ? 0.0
            : (1 - _list.value) * math.max(0, listHeight - _scroll.top);
        final frame = FullPlayerSheetFrame.at(
          spec,
          size,
          statusBar: insets.top,
          listTop: rows == null ? listHeight : _scroll.top + fall,
          rest: lead,
        );
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onTapUp: (details) {
            if (details.localPosition.dy < frame.top + spec.handleTop) {
              unawaited(Navigator.of(context).maybePop());
            }
          },
          child: Transform.translate(
            offset: Offset(0, frame.drop),
            child: Transform.scale(
              scale: frame.scale,
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(frame.lowerRadius),
                ),
                child: _surface(
                  context,
                  view,
                  frame: frame,
                  tokens: tokens,
                  size: size,
                  under: under,
                  listHeight: listHeight,
                  fall: fall,
                  lead: lead,
                  bottom: bottom,
                  statusBar: insets.top,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _surface(
    BuildContext context,
    FullPlayerView view, {
    required FullPlayerSheetFrame frame,
    required FullPlayerTokens tokens,
    required Size size,
    required double under,
    required double listHeight,
    required double fall,
    required double lead,
    required Widget bottom,
    required double statusBar,
  }) {
    final spec = view.style.sheet;
    final rows = _rows;
    final isEmpty = rows != null && rows.rows.isEmpty && rows.query.isNotEmpty;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: frame.top,
          bottom: 0,
          child: DecoratedBox(
            key: FullPlayerSheet.cardKey,
            decoration: BoxDecoration(
              color: tokens.sheet,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(frame.radius),
              ),
            ),
            child: const SizedBox.expand(),
          ),
        ),
        if (rows == null)
          Positioned(
            left: 0,
            right: 0,
            top: frame.top,
            bottom: 0,
            child: const ChromeSheetDragArea(child: SizedBox.expand()),
          ),
        if (rows != null)
          Positioned(
            left: 0,
            right: 0,
            top: under,
            height: listHeight,
            child: ClipRect(
              child: Transform.translate(
                offset: Offset(0, fall),
                child: Opacity(
                  opacity: _list.value,
                  child: NotificationListener(
                    onNotification: _onScrollEnd,
                    child: ChromeSheetContentPull(
                      builder: (context, physics) => FullPlayerTracks(
                        view: view,
                        list: rows,
                        scroll: _scroll,
                        lead: lead,
                        slots: widget.slots,
                        physics: physics,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (isEmpty)
          Positioned(
            left: 0,
            right: 0,
            top: under,
            height: listHeight,
            child: IgnorePointer(child: _nothing(context, view, rows)),
          ),
        if (frame.handle > 0)
          Positioned(
            left: (size.width - spec.handle.width) / 2,
            top: frame.top + spec.handleTop,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tokens.handle.withValues(
                    alpha: tokens.handle.a * frame.handle,
                  ),
                  borderRadius: BorderRadius.circular(spec.handle.height / 2),
                ),
                child: SizedBox.fromSize(size: spec.handle),
              ),
            ),
          ),
        if (spec.header case final header?)
          Positioned(
            left: 0,
            right: 0,
            top: statusBar,
            height: header.height,
            child: _Fades(
              isShown: frame.isPinned || _isSearching,
              motion: header.fade,
              child: _header(context, view, header),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _Leaves(
            away: _away,
            child: ChromeSurfaceBar(child: bottom),
          ),
        ),
        if (_small case final small?)
          Positioned.fill(child: _cover(context, view, small, size)),
      ],
    );
  }

  Widget _bottom(BuildContext context, FullPlayerView view, double edge) {
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final spec = view.style.controls;
    final stock = FullPlayerControls(
      view: view,
      slots: widget.slots,
      onCover: _showCover,
      hidesCover: _small != null && view.style.sheet.cover.flies,
    );
    // A pull from between its controls pulls the sheet.
    return ChromeSheetDragArea(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.block,
          border: spec.hasDivider
              ? Border(
                  top: BorderSide(
                    color: tokens.divider,
                    width: 1 / MediaQuery.devicePixelRatioOf(context),
                  ),
                )
              : null,
          boxShadow: [
            if (spec.shadow > 0)
              BoxShadow(color: tokens.shadow, blurRadius: spec.shadow),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: edge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              widget.slots.controls?.call(context, view, stock) ?? stock,
              ?widget.slots.below?.call(context, view),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(
    BuildContext context,
    FullPlayerView view,
    FullPlayerHeaderSpec spec,
  ) {
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final strings = ChromeStringsScope.fullPlayerOf(context);
    final face = ChromeTypography.of(context).copyWith(color: tokens.title);
    Widget button(ChromeIconId icon, String label, VoidCallback onTap) =>
        SizedBox.square(
          dimension: spec.button,
          child: FullPlayerButton(
            ink: spec.button / 2 - 2,
            label: label,
            onTap: onTap,
            child: ChromeIcon(icon, size: spec.glyph, color: tokens.icon),
          ),
        );
    final side = (spec.height - spec.button) / 2;
    final canSearch = view.full.policy.list?.search != null;
    final field = face.copyWith(fontSize: spec.fieldSize);
    final stock = ColoredBox(
      color: tokens.sheet,
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          PositionedDirectional(
            start: side,
            child: button(
              ChromeIconId.back,
              strings.back,
              () => unawaited(Navigator.of(context).maybePop()),
            ),
          ),
          PositionedDirectional(
            start: spec.titleInset,
            end: spec.button + side,
            child: !_isSearching
                ? Text(
                    strings.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: face.copyWith(
                      fontSize: spec.titleSize,
                      fontWeight: spec.titleWeight,
                    ),
                  )
                : Stack(
                    children: [
                      if (_text.text.isEmpty)
                        ExcludeSemantics(
                          child: Text(
                            strings.searchHint,
                            maxLines: 1,
                            style: field.copyWith(color: tokens.second),
                          ),
                        ),
                      Semantics(
                        label: strings.searchHint,
                        child: EditableText(
                          controller: _text,
                          focusNode: _focus,
                          style: field,
                          cursorColor: tokens.active,
                          backgroundCursorColor: tokens.iconIdle,
                          textInputAction: TextInputAction.search,
                        ),
                      ),
                    ],
                  ),
          ),
          if (canSearch && (!_isSearching || _text.text.isNotEmpty))
            PositionedDirectional(
              end: side,
              child: _isSearching
                  ? button(ChromeIconId.close, strings.clearSearch, _text.clear)
                  : button(ChromeIconId.search, strings.search, _openSearch),
            ),
        ],
      ),
    );
    return KeyedSubtree(
      key: FullPlayerSheet.headerKey,
      child: widget.slots.header?.call(context, view, stock) ?? stock,
    );
  }

  Widget _nothing(
    BuildContext context,
    FullPlayerView view,
    FullPlayerList list,
  ) {
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final strings = ChromeStringsScope.fullPlayerOf(context);
    final spec = view.style.nothing;
    final face = ChromeTypography.of(context);
    final stock = Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: spec.inset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ChromeIcon(
              ChromeIconId.audio,
              size: spec.glyph,
              color: tokens.iconIdle,
            ),
            SizedBox(height: spec.titleGap),
            Text(
              strings.nothingFound,
              textAlign: TextAlign.center,
              style: face.copyWith(
                fontSize: spec.titleSize,
                fontWeight: spec.titleWeight,
                color: tokens.title,
              ),
            ),
            SizedBox(height: spec.textGap),
            Text(
              strings.nothingFoundFor(list.query),
              textAlign: TextAlign.center,
              style: face.copyWith(
                fontSize: spec.textSize,
                color: tokens.second,
              ),
            ),
          ],
        ),
      ),
    );
    return widget.slots.nothingFound?.call(context, view, stock) ?? stock;
  }

  Widget _cover(
    BuildContext context,
    FullPlayerView view,
    Rect small,
    Size size,
  ) {
    final spec = view.style.sheet.cover;
    final head = view.style.controls.head;
    final item = view.shown.item;
    final strings = ChromeStringsScope.fullPlayerOf(context);
    return AnimatedBuilder(
      animation: _large,
      builder: (context, _) {
        final frame = FullPlayerCoverFrame.at(
          spec,
          size,
          t: _large.value,
          small: small,
          smallRadius: head.coverRadius,
        );
        return Semantics(
          button: true,
          label: strings.closeCover,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _hideCover,
            child: Stack(
              children: [
                if (frame.blur > 0)
                  Positioned.fill(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: frame.blur,
                        sigmaY: frame.blur,
                        tileMode: TileMode.clamp,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                Positioned.fromRect(
                  rect: frame.rect,
                  child: Opacity(
                    opacity: frame.alpha,
                    child: ValueListenableBuilder(
                      valueListenable: widget.full.factsOf(item),
                      builder: (context, facts, _) => FullPlayerArt(
                        key: FullPlayerSheet.coverKey,
                        item: item,
                        facts: facts,
                        extent: frame.rect.width,
                        radius: frame.radius,
                        slot: widget.slots.art,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shows its child or not, and lets no press through to one that is hidden.
class _Fades extends StatelessWidget {
  const _Fades({
    required this.isShown,
    required this.motion,
    required this.child,
  });

  final bool isShown;
  final MotionSpec motion;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !isShown,
    child: ExcludeSemantics(
      excluding: !isShown,
      child: AnimatedOpacity(
        opacity: isShown ? 1 : 0,
        duration: ChromeMotionScope.of(context).speed.scale(motion.duration),
        curve: motion.curve,
        child: child,
      ),
    ),
  );
}

/// Takes its child down out of the page.
class _Leaves extends StatelessWidget {
  const _Leaves({required this.away, required this.child});

  final Animation<double> away;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: away,
    child: child,
    builder: (context, child) => IgnorePointer(
      ignoring: away.value > 0,
      child: ExcludeSemantics(
        excluding: away.value > 0,
        child: FractionalTranslation(
          translation: Offset(0, away.value),
          child: child,
        ),
      ),
    ),
  );
}
