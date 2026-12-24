import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatMessageMenuPicker,
        ChatMessageMenuPickerLeave,
        ChatMessageMenuPresentation;
import 'package:chat_ui/src/reactions/reaction_flight.dart';
import 'package:chat_ui/src/reactions/reaction_picker_layout.dart';
import 'package:chat_ui/src/reactions/reaction_picker_policy.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_shell/panel_shell.dart';

/// The **full reaction picker** a message menu's strip expands into: a search
/// field, the strip's reactions first, the rest of them under a title, then
/// the host's packs of custom emoji.
///
/// The strip's own pictures go to the first cells while the picker opens out
/// of the strip, and back as it closes into it. A press on a cell is the
/// menu's result, with where the picture was, so the host's flight starts
/// there; the picker fades with the menu, the cell left empty while its
/// picture is on its way ([flight]). A press on a custom emoji the user may
/// not choose ([customAvailable]) goes to [onUnavailable] and leaves the
/// picker open.
///
/// It is the panels' catalogue page with a policy of its own
/// ([ReactionPickerPolicy]), placed and timed by [ReactionPickerLayout] for
/// the menu's presentation. Return it from the menu's `pickerBuilder`: it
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
    this.customAvailable = true,
    this.onUnavailable,
    this.flight,
    this.contextMenuBuilder,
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

  /// Whether the user may choose a custom emoji. A [flat] list's own are the
  /// chat's to allow, and never locked.
  final bool customAvailable;

  /// Called for a press on a custom emoji the user may not choose.
  final ValueChanged<Reaction>? onUnavailable;

  /// The chat's flight.
  final ReactionFlight? flight;

  /// The context menu of the search field's text.
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  /// How long after a press another is dropped.
  static const Duration guardWindow = Duration(milliseconds: 300);

  @override
  State<ReactionPicker> createState() => _ReactionPickerState();
}

class _ReactionPickerState extends State<ReactionPicker>
    with TickerProviderStateMixin {
  static const String _pageId = 'reactions';

  late final ReactionPickerLayout _layout = ReactionPickerLayout.of(
    widget.session.presentation,
  );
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
  late final PanelShellController _shell = PanelShellController(
    pages: [
      PanelPage(
        id: _pageId,
        tab: const PanelTab(icon: ChromeIconId.search, labelKey: _pageId),
        // The page is built below, not by a shell.
        builder: (_, _) => const SizedBox.shrink(),
        capabilities: ReactionPickerPolicy.capabilitiesOf(
          search: _search != null,
        ),
      ),
    ],
  )..updatePresence(visible: true, opening: false);
  late final PanelPageHost _host = _shell.hostFor(_pageId);
  late final StreamSubscription<PanelEvent> _$events;

  // 0 in the strip, 1 open.
  late final AnimationController _open = AnimationController(vsync: this);
  Curve _curve = Curves.linear;

  // 1 while it shows, 0 gone with the menu.
  late final AnimationController _shown = AnimationController(
    vsync: this,
    value: 1,
    duration: ReactionPickerLayout.fade,
  );

  // Runs while a press is dropped.
  Timer? _$guard;

  // The strip's pictures are drawn over the cells they go to, not in them.
  bool _moving = true;
  Reaction? _flown;
  ReactionPickerPolicy? _policy;
  bool _started = false;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _$events = _shell.events.listen(_onEvent);
    widget.session
      ..onBack = _shell.handleBack
      ..addListener(_onLeave);
    widget.flight?.addListener(_onFlight);
    _open.addListener(_onProgress);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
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
    widget.session.removeListener(_onLeave);
    _$guard?.cancel();
    unawaited(_$events.cancel());
    _open.dispose();
    _shown.dispose();
    _shell.dispose();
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
    if (!done || widget.session.leave != null) return;
    widget.session.entered();
    setState(() => _moving = false);
  }

  void _onLeave() {
    switch (widget.session.leave) {
      case null:
        return;
      case ChatMessageMenuPickerLeave.toStrip:
        unawaited(_leaveToStrip());
      case ChatMessageMenuPickerLeave.withMenu:
        unawaited(_leaveWithMenu());
    }
  }

  Future<void> _leaveToStrip() async {
    _shell.closeSearch();
    // The pictures go back from the first rows.
    _shell.controllers
        .obtain(_pageId, CatalogPageController.new)
        .catalog
        .jumpTo(0);
    setState(() => _moving = true);
    final done = await _play(
      to: 0,
      delay: ReactionPickerLayout.closeDelay,
      duration: ReactionPickerLayout.close,
      curve: Curves.ease,
    );
    if (done && widget.session.leave == ChatMessageMenuPickerLeave.toStrip) {
      widget.session.hidden();
    }
  }

  Future<void> _leaveWithMenu() async {
    _shell.releaseSearchFocus();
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

  bool get _customAvailable => widget.customAvailable || widget.flat;

  void _onPick(Reaction reaction, PickSource source, Rect? cell) {
    final session = widget.session;
    if (!session.isEntered || session.leave != null) return;
    if (_$guard?.isActive ?? false) return;
    _$guard = Timer(ReactionPicker.guardWindow, () {});
    if (reaction case Reaction$Custom() when !_customAvailable) {
      widget.onUnavailable?.call(reaction);
      return;
    }
    _flown = reaction;
    session.choose(
      reaction,
      Rect.fromCenter(
        center: (cell ?? session.origin.strip).center,
        width: _layout.strip.picture,
        height: _layout.strip.picture,
      ),
      source: source,
    );
  }

  ReactionPickerPolicy _policyFor(int columns, ReactionStrings words) {
    final away = {
      if (_moving) ...widget.session.origin.slots.keys,
      if (_out) ?_flown,
    };
    final known = _policy;
    // A new policy lays every section out again.
    if (known != null &&
        known.columns == columns &&
        identical(known.words, words) &&
        setEquals(known.away, away)) {
      return known;
    }
    return _policy = ReactionPickerPolicy(
      set: widget.set,
      words: words,
      layout: _layout,
      columns: columns,
      search: _search != null,
      chosen: widget.chosen,
      away: away,
      customAvailable: _customAvailable,
    );
  }

  @override
  Widget build(BuildContext context) {
    final words = ChromeStringsScope.of(context).reaction;
    final room = ReactionPickerRoom(
      strip: widget.session.origin.strip,
      screen: MediaQuery.sizeOf(context),
      padding: MediaQuery.viewPaddingOf(context),
      keyboard: MediaQuery.viewInsetsOf(context).bottom,
      count: widget.reactions.length,
      flat: _search == null,
      packs: widget.packs != null && !widget.flat,
      direction: Directionality.of(context),
    );
    final target = _layout.rectIn(room);
    final page = PanelArrangementScope(
      arrangement: switch (widget.session.presentation) {
        ChatMessageMenuPresentation.sheet => PanelArrangement.touch,
        ChatMessageMenuPresentation.popup => PanelArrangement.pointer,
      },
      child: PanelBackgroundScope(
        color: const Color(0x00000000),
        child: PanelSearchFieldScope(
          controller: _shell,
          contextMenuBuilder: widget.contextMenuBuilder,
          child: CatalogPage(
            host: _host,
            source: _collections,
            searchSource: _search,
            assets: widget.assets,
            policy: _policyFor(_layout.columnsIn(target.width), words),
            padding: EdgeInsets.only(
              top: room.flat ? ReactionPickerLayout.sideRoom : 0,
              bottom: ReactionPickerLayout.bottomPadding,
            ),
          ),
        ),
      ),
    );
    return ChromeTextRoot(
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: words.picker,
        child: FadeTransition(
          opacity: _shown,
          child: TweenAnimationBuilder<Rect?>(
            tween: RectTween(end: target),
            duration: _still
                ? Duration.zero
                : ReactionPickerLayout.keyboardMove,
            curve: Curves.easeOut,
            child: page,
            builder: (context, open, page) => AnimatedBuilder(
              animation: _open,
              child: page,
              builder: (context, page) =>
                  _picker(open ?? target, room, _progress, page!),
            ),
          ),
        ),
      ),
    );
  }

  Widget _picker(Rect open, ReactionPickerRoom room, double p, Widget page) {
    final strip = room.strip;
    final now = Rect.lerp(strip, open, p)!;
    final slots = widget.session.origin.slots.values;
    return Stack(
      children: [
        Positioned.fromRect(
          rect: now,
          child: _Surface(
            presentation: widget.session.presentation,
            radius:
                strip.height / 2 +
                (_layout.radiusOf(room) - strip.height / 2) * p,
            // Laid out as it is when open: only what shows of it grows.
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: open.width,
              maxWidth: open.width,
              minHeight: open.height,
              maxHeight: open.height,
              child: Transform.translate(
                offset: open.topLeft - now.topLeft,
                child: Opacity(opacity: p.clamp(0.0, 1.0), child: page),
              ),
            ),
          ),
        ),
        if (_moving)
          for (final (index, slot) in slots.indexed)
            Positioned.fromRect(
              rect: Rect.lerp(
                _layout.strip.pictureIn(slot),
                _layout.pictureAt(index, open, room),
                p,
              )!,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: ReactionPicture(
                    reaction: widget.session.origin.slots.keys.elementAt(index),
                    set: widget.set,
                    extent: _layout.strip.picture,
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

/// The picker's surface: a phone's menu glass, a desktop's menu card.
class _Surface extends StatelessWidget {
  const _Surface({
    required this.presentation,
    required this.radius,
    required this.child,
  });

  final ChatMessageMenuPresentation presentation;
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
          child: body,
        );
      case ChatMessageMenuPresentation.popup:
        final tokens = ChromeThemeScope.pointerMenuOf(context);
        final corners = BorderRadius.circular(radius);
        return DecoratedBox(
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
        );
    }
  }
}
