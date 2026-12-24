import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatMessageMenuPicker,
        ChatMessageMenuPickerPhase,
        ChatMessageMenuStripSlots,
        ChatMessageMenuPresentation;
import 'package:chat_ui/src/reactions/reaction_flight.dart';
import 'package:chat_ui/src/reactions/reaction_picker_layout.dart';
import 'package:chat_ui/src/reactions/reaction_picker_policy.dart';
import 'package:chat_ui/src/reactions/reaction_strip_picture.dart';
import 'package:chat_ui/src/reactions/reaction_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:panel_catalog/panel_catalog.dart' show CatalogLeafMark;
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_shell/panel_shell.dart';

/// The **full reaction picker** a message menu's strip expands into: a search
/// field, the strip's reactions first, the rest of them under a title, then
/// the host's packs of custom emoji with a tab for each over it all.
///
/// The strip's own pictures go to the first cells while the picker opens out
/// of the strip, and back as it closes into it; the control that opened it
/// goes with its end and fades. A press on a cell is the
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
    _page.closeSearch();
    // The pictures go back from the first rows.
    _page.host.controllers
        .obtain(_page.host.pageId, CatalogPageController.new)
        .catalog
        .jumpTo(0);
    setState(() {
      _moving = true;
      _from = widget.session.origin.atRest;
    });
    final done = await _play(
      to: 0,
      delay: _layout.closeDelay,
      duration: _layout.close,
      curve: _layout.closeCurve,
    );
    if (done && widget.session.phase == ChatMessageMenuPickerPhase.toStrip) {
      widget.session.hidden();
    }
  }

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
    final away = {if (_moving) ..._from.slots.keys, if (_out) ?_flown};
    final known = _policy;
    // A new policy lays every section out again.
    if (known != null &&
        known.width == width &&
        identical(known.words, words) &&
        setEquals(known.away, away)) {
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
      resultOf: widget.resultOf,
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
    final width = _layout.rectIn(roomOver(0)).width;
    _pictureSide = _layout.pictureSideIn(width);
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
      builder: (context, page) =>
          _picker(context, open, roomOver(0), _progress, page!),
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

  Widget _picker(
    BuildContext context,
    Rect open,
    ReactionPickerRoom room,
    double p,
    Widget page,
  ) {
    final strip = _from.strip;
    final now = Rect.lerp(strip, open, p)!;
    final slots = _from.slots;
    final gone = (1 - p).clamp(0.0, 1.0);
    // What is in the picker comes from where the strip had it.
    final start = switch (slots.values.firstOrNull) {
      final first? => first.center - _layout.cellAt(0, open, room).center,
      null => Offset.zero,
    };
    return Stack(
      children: [
        Positioned.fromRect(
          rect: now,
          child: _Surface(
            presentation: widget.session.presentation,
            opacity: _shown.value,
            radius: lerpDouble(strip.height / 2, _layout.radiusOf(room), p)!,
            // Laid out as it is when open: only what shows of it grows.
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: open.width,
              maxWidth: open.width,
              minHeight: open.height,
              maxHeight: open.height,
              child: Transform.translate(
                offset: open.topLeft - now.topLeft + start * (1 - p),
                child: Opacity(opacity: p.clamp(0.0, 1.0), child: page),
              ),
            ),
          ),
        ),
        if (_moving)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: _shown.value,
                  child: Stack(
                    children: [
                      for (final MapEntry(key: reaction, value: slot)
                          in slots.entries)
                        ?_travelling(context, reaction, slot, open, room, p),
                      if (_from.control case (
                        :final slot,
                        :final picture,
                      ) when gone > 0)
                        Positioned.fromRect(
                          // It keeps to the end of what grows.
                          rect: slot.shift(
                            Offset(switch (room.direction) {
                              TextDirection.ltr => now.right - strip.right,
                              TextDirection.rtl => now.left - strip.left,
                            }, 0),
                          ),
                          child: Opacity(
                            opacity: gone,
                            child: Transform.scale(
                              scale: gone,
                              child: Builder(builder: picture),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // The picture of [reaction] on its way from [slot] to its cell; one with no
  // cell in sight goes where it is.
  Widget? _travelling(
    BuildContext context,
    Reaction reaction,
    Rect slot,
    Rect open,
    ReactionPickerRoom room,
    double p,
  ) {
    final index = widget.reactions.indexOf(reaction);
    final from = _layout.strip.pictureIn(slot);
    final chosen = widget.chosen.contains(reaction);
    final cell = index < 0 ? null : _layout.cellAt(index, open, room);
    final lands = cell != null && open.contains(cell.center);
    final to = lands ? _layout.pictureAt(index, open, room) : from;
    final scale = chosen
        ? lerpDouble(_layout.strip.chosenScale, CatalogLeafMark.chosenScale, p)!
        : 1.0;
    final picture = Center(
      child: Transform.scale(
        scale: scale * lerpDouble(from.width, to.width, p)! / _pictureSide,
        child: ReactionStripPicture(
          reaction: reaction,
          set: widget.set,
          // The cell's own size: the two are one piece of content, which
          // goes on where it is as the cell takes over.
          extent: _pictureSide,
          loops: true,
        ),
      ),
    );
    if (!lands) {
      final gone = (1 - p).clamp(0.0, 1.0);
      return gone == 0
          ? null
          : Positioned.fromRect(
              rect: slot,
              child: Opacity(opacity: gone, child: picture),
            );
    }
    final disc = Rect.fromCenter(
      center: slot.center,
      width: slot.width - 2,
      height: slot.width - 2,
    );
    final box = Rect.lerp(disc, cell.deflate(1), p)!;
    return Positioned.fromRect(
      key: ValueKey(reaction),
      rect: box,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: chosen
              ? ChromeCatalogTheme.pressInkOf(
                  ChromeThemeScope.paletteOf(context),
                )
              : null,
          borderRadius: BorderRadius.circular(
            lerpDouble(
              disc.width / 2,
              _layout.markRadius,
              p,
            )!.clamp(0, double.infinity),
          ),
        ),
        child: OverflowBox(
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: picture,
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
