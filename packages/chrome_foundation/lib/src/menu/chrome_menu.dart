import 'dart:async';
import 'dart:math' as math;

import 'package:chrome_foundation/src/cue/chrome_cues.dart';
import 'package:chrome_foundation/src/cue/chrome_moment.dart';
import 'package:chrome_foundation/src/menu/chrome_back_claim.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_entry.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_fit.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_gesture.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_look.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_pages.dart';
import 'package:chrome_foundation/src/menu/overlay_back_button_listener.dart';
import 'package:chrome_foundation/src/motion/chrome_menu_timing.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/sheet/chrome_sheet_route.dart'
    show ChromeTextRoot;
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Opens **chrome menus**: one menu family under two looks (the glass menu
/// and the classic popup, `ChromeMenuLook`), one gesture and dismissal
/// policy ([ChromeMenuGesture]) and one anchored fit ([ChromeMenuFit]).
///
/// A menu is an overlay entry in the page's overlay, not a route: a pushed
/// route makes the navigator cancel every pointer down in it, which would
/// end the held press that opened the menu before it could slide over the
/// rows. It claims the page's back until it closes ([ChromeBackClaim]: a back
/// closes a page of the menu, then the menu; the page's own pop scope asks
/// the claim before it acts), listens
/// to a root back dispatcher where there is one, takes Escape, and closes on
/// a press outside, which it swallows. Closing, it takes no input: a press
/// goes to what is under it. Opening, it closes the keyboard and gives none
/// back.
///
/// Most hosts use a [ChromeMenuAnchor] around the control; [show] is for a
/// control that knows its own rectangle (a button inside a sheet).
abstract final class ChromeMenu {
  /// How soon after the open a press inside the anchor's box closes the
  /// menu: the second tap of a double tap on the control.
  static const Duration doubleTapWindow = ChromeMenuTiming.doubleTapWindow;

  /// Opens a menu of [entries] at [anchor] (global) in [look], at the look's
  /// placement unless [placement] is given. [byHold] when a held press
  /// opened it: it plays the platform's long-press feedback, and the
  /// handle's [ChromeMenuHandle.track] and [ChromeMenuHandle.release] then
  /// slide the press over the rows. Whether that press, lifted past the
  /// rows, leaves the menu open is [pinsOnLift], the look's
  /// ([ChromeMenuLook.pinsOnLift]) when null.
  static ChromeMenuHandle show(
    BuildContext context, {
    required Rect anchor,
    required List<ChromeMenuEntry> entries,
    required ChromeMenuLook look,
    ChromeMenuPlacement? placement,
    bool byHold = false,
    bool? pinsOnLift,
    String? dismissLabel,
  }) {
    final handle = ChromeMenuHandle._();
    if (byHold) ChromeCues.play(ChromeMoment.menuHeld);
    // A menu closes the keyboard and gives none back (dart-flutter §10.2):
    // nothing keeps a focused field to restore on the menu's pop.
    // A page's own scope lets go too, or the menu would not hear Escape; it
    // has its keys again once the menu has gone.
    final focus = FocusManager.instance.primaryFocus;
    focus?.unfocus();
    final page = ModalRoute.of(context);
    final session = _MenuSession(
      handle: handle,
      anchor: anchor,
      entries: entries,
      look: look,
      placement: placement ?? look.placement,
      byHold: byHold,
      pinsOnLift: pinsOnLift ?? look.pinsOnLift,
      dismissLabel: dismissLabel,
      backDispatcher: Router.maybeOf(context)?.backButtonDispatcher,
      anchorShown: () =>
          context.mounted && (ModalRoute.isCurrentOf(context) ?? true),
    );
    handle._session = session;
    session
      .._claim = ChromeBackClaim.hold(
        page,
        onBack: () => session.dispatch(const ChromeMenuEvent.back()),
      )
      ..insert(Overlay.of(context));
    if (focus case final FocusScopeNode scope) {
      unawaited(handle.closed.then((_) => _giveBack(scope, page)));
    }
    return handle;
  }

  /// Gives [scope] its focus back once the menu is out of the tree, unless
  /// what was chosen put it elsewhere: in a field, or on another route.
  static void _giveBack(FocusScopeNode scope, ModalRoute<Object?>? page) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!(page?.isCurrent ?? true)) return;
        final manager = FocusManager.instance..applyFocusChangesIfNeeded();
        if (scope.ancestors.contains(manager.primaryFocus)) {
          scope.requestFocus();
        }
      });
}

/// An open chrome menu: drives the press that opened it, closes it, and says
/// when it has gone.
final class ChromeMenuHandle {
  ChromeMenuHandle._();

  _MenuSession? _session;
  final Completer<void> _closed = Completer<void>();
  final ValueNotifier<ChromeMenuPhase> _$phase = ValueNotifier(
    const ChromeMenuPhase.closed(),
  );

  /// Where the menu is in [ChromeMenuGesture]'s table.
  ValueListenable<ChromeMenuPhase> get phase => _$phase;

  /// Whether the menu is still up (it is, while it closes).
  bool get isOpen => !_closed.isCompleted;

  /// Completes once the menu has gone.
  Future<void> get closed => _closed.future;

  /// How far the menu had grown when its close began (1 open, less when it
  /// closed during its open), for an anchor that settles after it.
  double get closedFrom => _session?.stage.closedFrom ?? 1;

  /// Where the menu is, in its overlay's coordinates: for a host that closes
  /// a menu a resting pointer opened once the pointer has left it. Empty once
  /// the menu has gone.
  Rect get bounds => switch (_session) {
    final session? when isOpen => session.stage.menu,
    _ => Rect.zero,
  };

  /// Closes the menu, if it is up.
  void close() => _session?.dispatch(const ChromeMenuEvent.close());

  /// The held press moved to [global]: marks the row under it.
  void track(Offset global) =>
      _session?.dispatch(ChromeMenuEvent.slide(_session!.hitAt(global)));

  /// The held press lifted: chooses the row it marked; none marked, the menu
  /// stays open when it pins on a lift ([ChromeMenu.show]'s `pinsOnLift`)
  /// and closes when it does not.
  void release() => _session?.dispatch(const ChromeMenuEvent.lift());

  /// The held press was cancelled: unmarks the row.
  void cancel() => _session?.dispatch(const ChromeMenuEvent.cancel());

  /// Puts [entries] in place of the menu's first rows while it is up, as the
  /// host's rows change under it (an action taken away): the menu fits
  /// itself around them again. A page opened over the first rows stays;
  /// a closing menu keeps what it shows.
  void replaceEntries(List<ChromeMenuEntry> entries) =>
      _session?.replaceRoot(entries);

  void _finish() {
    if (_closed.isCompleted) return;
    _closed.complete();
    _$phase.dispose();
  }
}

// --- The session ---------------------------------------------------------------

final class _MenuSession implements ChromeMenuRowHandle {
  _MenuSession({
    required this.handle,
    required this.anchor,
    required this.entries,
    required this.look,
    required this.placement,
    required this.byHold,
    required this.pinsOnLift,
    required this.dismissLabel,
    required this.backDispatcher,
    required this.anchorShown,
  });

  final ChromeMenuHandle handle;
  final Rect anchor;
  final List<ChromeMenuEntry> entries;
  final ChromeMenuLook look;
  final ChromeMenuPlacement placement;
  final bool byHold;
  final bool pinsOnLift;
  final String? dismissLabel;
  final BackButtonDispatcher? backDispatcher;
  final bool Function() anchorShown;

  late final ChromeMenuStage stage = ChromeMenuStage._(
    anchor: anchor,
    byHold: byHold,
    // Out of the look's listener: a close that is over at once (an instant
    // speed) reports from inside the stage's own notification.
    gone: () => scheduleMicrotask(() => dispatch(const ChromeMenuEvent.gone())),
  );

  /// The pages and the marked row.
  late final ChromeMenuPager pager = ChromeMenuPager(
    entries: entries,
    style: look.style,
  );

  final GlobalKey<_MenuViewState> view = GlobalKey();

  OverlayEntry? _entry;
  ChromeBackClaim? _claim;
  Stopwatch? _sinceOpen;

  ChromeMenuPhase get phase => handle._$phase.value;

  List<ChromeMenuEntry> get page => pager.page;

  void insert(OverlayState overlay) {
    _entry = OverlayEntry(
      builder: (context) => ChromeTextRoot(
        child: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
          },
          child: Actions(
            actions: {
              DismissIntent: CallbackAction<DismissIntent>(
                onInvoke: (_) {
                  dispatch(const ChromeMenuEvent.back());
                  return null;
                },
              ),
            },
            child: Focus(
              autofocus: true,
              child: OverlayBackButtonListener(
                parentDispatcher: backDispatcher,
                onBackButtonPressed: () async {
                  if (phase is! ChromeMenuPhase$Open) return false;
                  dispatch(const ChromeMenuEvent.back());
                  return true;
                },
                child: _MenuView(key: view, session: this),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
    _sinceOpen = Stopwatch()..start();
    dispatch(ChromeMenuEvent.open(byHold: byHold, pinsOnLift: pinsOnLift));
  }

  /// Plays [event] through the policy.
  void dispatch(ChromeMenuEvent event) {
    if (handle._closed.isCompleted) return;
    final step = ChromeMenuGesture.step(phase, event);
    handle._$phase.value = step.phase;
    switch (step.effect) {
      case ChromeMenuEffect$None() || ChromeMenuEffect$Show():
        break;
      case ChromeMenuEffect$Mark(:final hit):
        pager.marked.value = hit;
      case ChromeMenuEffect$Choose(:final row):
        pager.marked.value = const ChromeMenuHit.none();
        stage._close();
        if (page[row] case ChromeMenuAction(:final onSelected)) onSelected();
        // A row that opened a page takes the menu with it: the page covers
        // the anchor, and a menu closing over it would draw on top.
        if (!anchorShown()) discard();
      case ChromeMenuEffect$OpenPage(:final row):
        pager.marked.value = const ChromeMenuHit.none();
        if (pager.push(row)) view.currentState?.paged(forward: true);
      case ChromeMenuEffect$ClosePage():
        pager.marked.value = const ChromeMenuHit.none();
        if (pager.pop()) view.currentState?.paged(forward: false);
      case ChromeMenuEffect$Close():
        pager.marked.value = const ChromeMenuHit.none();
        stage._close();
    }
    switch (step.phase) {
      case ChromeMenuPhase$Closed():
        discard();
      case ChromeMenuPhase$Closing():
        // On its way out it takes no input: the next back is the page's.
        _claim?.release();
      case ChromeMenuPhase$Open():
        break;
    }
  }

  /// Puts [entries] in place of the root page's rows. On the root page a
  /// finger's mark is dropped first: the row it marked may have moved.
  void replaceRoot(List<ChromeMenuEntry> entries) {
    if (handle._closed.isCompleted || stage.closing) return;
    if (pager.pages.length == 1) {
      dispatch(const ChromeMenuEvent.slide(ChromeMenuHit.none()));
    }
    pager.replaceRoot(entries);
    view.currentState?._relayout();
  }

  /// Takes the menu away at once.
  void discard() {
    if (handle._closed.isCompleted) return;
    _claim?.release();
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    // The stage and the marks are left to the collector, not disposed: the
    // overlay's widgets still hold them until the entry's removal unmounts
    // them, after this.
    stage._disposed = true;
    handle._finish();
  }

  @override
  void close() => dispatch(const ChromeMenuEvent.close());

  void tap(ChromeMenuHit hit) => dispatch(ChromeMenuEvent.tap(hit));

  /// What lies under [global]: a row of the page shown, its back row, or
  /// nothing.
  ChromeMenuHit hitAt(Offset global) => pager.hitAt(global);

  void pointerDown(PointerDownEvent event) {
    final since = _sinceOpen?.elapsed ?? Duration.zero;
    if (since < ChromeMenu.doubleTapWindow &&
        !byHold &&
        anchor.contains(event.position)) {
      dispatch(const ChromeMenuEvent.anchorAgain());
    }
  }
}

// --- The stage -----------------------------------------------------------------

/// What a **chrome menu**'s look draws: where the anchor and the menu are,
/// the rows (built, marked and paged by the menu), and whether the menu is
/// closing. The look plays its open and close and tells the stage when the
/// close is over ([gone]).
final class ChromeMenuStage extends ChangeNotifier {
  ChromeMenuStage._({
    required this.anchor,
    required this.byHold,
    required VoidCallback gone,
  }) : _gone = gone;

  /// The anchor's rectangle, in the overlay's coordinates.
  final Rect anchor;

  /// Whether a held press opened the menu.
  final bool byHold;

  final VoidCallback _gone;
  Rect _menu = Rect.zero;
  ChromeMenuSide _side = ChromeMenuSide.below;
  bool _closing = false;
  bool _disposed = false;

  /// The open menu's rectangle, fitted to the screen; it moves while a page
  /// opens or closes.
  Rect get menu => _menu;

  /// The side of the anchor the menu took.
  ChromeMenuSide get side => _side;

  /// Whether the menu is closing.
  bool get closing => _closing;

  /// How far the menu had grown when its close began, which the look sets
  /// as the close starts (1 when it was open).
  double closedFrom = 1;

  /// The look's close is over: the menu goes.
  void gone() {
    if (!_disposed) _gone();
  }

  void _place(Rect menu, ChromeMenuSide side) {
    if (menu == _menu && side == _side) return;
    _menu = menu;
    _side = side;
    if (!_disposed) notifyListeners();
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    if (!_disposed) notifyListeners();
  }
}

// --- The view ------------------------------------------------------------------

class _MenuView extends StatefulWidget {
  const _MenuView({required this.session, super.key});

  final _MenuSession session;

  @override
  State<_MenuView> createState() => _MenuViewState();
}

class _MenuViewState extends State<_MenuView> with TickerProviderStateMixin {
  _MenuSession get _session => widget.session;

  late final AnimationController _$page = AnimationController(
    vsync: this,
    value: 1,
  );
  Rect? _pageFrom;
  Curve _pageCurve = Curves.linear;
  bool _forward = true;

  @override
  void initState() {
    super.initState();
    _$page.addListener(_relayout);
    _session.stage.addListener(_onStage);
  }

  @override
  void dispose() {
    _session.stage.removeListener(_onStage);
    _$page.dispose();
    super.dispose();
  }

  void _onStage() {
    if (mounted) setState(() {});
  }

  void _relayout() {
    if (mounted) setState(() {});
  }

  /// A page opened ([forward]) or closed: the rows slide and the menu
  /// resizes from where it stands.
  void paged({required bool forward}) {
    final speed = ChromeMotionScope.of(context).speed;
    setState(() {
      _pageFrom = _session.stage.menu;
      _forward = forward;
    });
    final page = _session.look.page.withSpeed(speed);
    _pageCurve = page.curve;
    _$page
      ..duration = page.duration
      ..value = 0;
    unawaited(_$page.forward().orCancel.then((_) {}, onError: (Object _) {}));
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final look = session.look;
    final style = look.style;
    final screen = MediaQuery.sizeOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bounds = Rect.fromLTRB(
      style.screenMargin,
      viewPadding.top,
      screen.width - style.screenMargin,
      screen.height -
          math.max(viewPadding.bottom, keyboard) -
          style.screenMargin,
    );
    final size = session.pager.sizeOf(context, bounds.width);
    final fitted = ChromeMenuFit.place(
      anchor: session.anchor,
      size: size,
      bounds: bounds,
      placement: session.placement,
      textDirection: Directionality.of(context),
    );
    final t = _pageCurve.transform(_$page.value);
    final rect = switch (_pageFrom) {
      final from? when _$page.isAnimating => Rect.lerp(from, fitted.rect, t)!,
      _ => fitted.rect,
    };
    session.stage._place(rect, fitted.side);

    final colors = look.colorsOf(ChromeThemeScope.paletteOf(context));
    final rows = ChromeMenuPageRows(
      pager: session.pager,
      handle: session,
      onTap: session.tap,
      colors: colors,
      height: rect.height,
      width: fitted.rect.width,
      slide: _$page.isAnimating ? (1 - t) * (_forward ? 1 : -1) : 0,
    );
    final closing = session.stage.closing;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: session.pointerDown,
      // Closing, the menu takes nothing: a press goes to what is under it.
      child: IgnorePointer(
        ignoring: closing,
        child: Stack(
          children: [
            Positioned.fill(
              child: Semantics(
                label: session.dismissLabel,
                onTap: () => session.dispatch(const ChromeMenuEvent.outside()),
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (_) =>
                      session.dispatch(const ChromeMenuEvent.outside()),
                ),
              ),
            ),
            Positioned.fill(
              child: look.buildMenu(
                context,
                session.stage,
                ChromeMenuRowsScope(colors: colors, child: rows),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- The anchor ----------------------------------------------------------------

/// The control a **chrome menu** opens from: a tap on a button inside it
/// calls `ChromeMenuAnchor.of(context).open()`, a press held on a
/// [ChromeMenuTrigger] inside it opens the menu and slides over the rows.
///
/// The [look] decides how the control looks while its menu is up (the glass
/// look hides it, its shape grows out of it, and settles it after the
/// close). A burst of opens opens one menu: an open while the menu is up or
/// still closing does nothing.
class ChromeMenuAnchor extends StatefulWidget {
  /// An anchor of [child] for a menu of [entries] in [look].
  const ChromeMenuAnchor({
    required this.entries,
    required this.look,
    required this.child,
    this.placement,
    this.pinsOnLift,
    this.dismissLabel,
    this.onOpenChanged,
    super.key,
  });

  /// The menu's rows, read each time it opens.
  final List<ChromeMenuEntry> Function() entries;

  /// How the menu looks and moves.
  final ChromeMenuLook look;

  /// The control.
  final Widget child;

  /// Where the menu stands against the control; null is the look's.
  final ChromeMenuPlacement? placement;

  /// Whether a held press on the control ([ChromeMenuTrigger]), lifted past
  /// the rows, leaves the menu open; null is the look's
  /// ([ChromeMenuLook.pinsOnLift]).
  final bool? pinsOnLift;

  /// What a tap outside the menu is named to assistive technology.
  final String? dismissLabel;

  /// Called with true as the menu opens and with false once it has gone.
  final ValueChanged<bool>? onOpenChanged;

  /// The nearest anchor's state.
  static ChromeMenuAnchorState of(BuildContext context) {
    final state = maybeOf(context);
    assert(state != null, 'no ChromeMenuAnchor above this context');
    return state!;
  }

  /// The nearest anchor's state, or null outside one (a copy of the
  /// control drawn inside its open menu).
  static ChromeMenuAnchorState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<ChromeMenuAnchorState>();

  @override
  State<ChromeMenuAnchor> createState() => ChromeMenuAnchorState();
}

/// The state of a [ChromeMenuAnchor]: opens and closes its menu.
class ChromeMenuAnchorState extends State<ChromeMenuAnchor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$settle = AnimationController(vsync: this);
  final ValueNotifier<bool> _$isOpen = ValueNotifier<bool>(false);
  ChromeMenuHandle? _$handle;
  double _closedFrom = 1;

  /// Whether the menu is up, from its open until it has gone.
  ValueListenable<bool> get isOpen => _$isOpen;

  /// The open menu, if one is up.
  ChromeMenuHandle? get handle => _$handle;

  @override
  void dispose() {
    _$handle?._session?.discard();
    _$settle.dispose();
    _$isOpen.dispose();
    super.dispose();
  }

  /// Opens the menu; completes once it has gone. Does nothing while it is
  /// up. [byHold] when a held press opened it.
  Future<void> open({bool byHold = false}) async {
    if (_$handle != null) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final handle = _$handle = ChromeMenu.show(
      context,
      anchor: anchor,
      entries: widget.entries(),
      look: widget.look,
      placement: widget.placement,
      byHold: byHold,
      pinsOnLift: widget.pinsOnLift,
      dismissLabel: widget.dismissLabel,
    );
    _$settle.stop();
    setState(() => _$isOpen.value = true);
    widget.onOpenChanged?.call(true);
    await handle.closed;
    if (_$handle == handle) _$handle = null;
    if (!mounted) return;
    _closedFrom = handle.closedFrom;
    setState(() => _$isOpen.value = false);
    widget.onOpenChanged?.call(false);
    final settle = widget.look.settleDuration;
    if (settle > Duration.zero && _closedFrom > 0) {
      _$settle.duration = ChromeMotionScope.of(context).speed.scale(settle);
      unawaited(_$settle.forward(from: 0));
    }
  }

  /// Closes the menu, if it is up.
  void close() => _$handle?.close();

  /// Marks the row under [global], the finger of the press that opened the
  /// menu.
  void track(Offset global) => _$handle?.track(global);

  /// Chooses the row that finger marked as it slid; with none marked the
  /// menu stays open or closes, as it pins on a lift or not
  /// ([ChromeMenuAnchor.pinsOnLift]).
  void release() => _$handle?.release();

  /// Unmarks the row: the press was cancelled.
  void untrack() => _$handle?.cancel();

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _$settle,
    builder: (context, child) => widget.look.buildAnchor(
      context,
      ChromeMenuAnchorView(
        open: _$isOpen.value,
        closedFrom: _closedFrom,
        settle: _$settle.isAnimating ? _$settle.value : null,
      ),
      child!,
    ),
    child: widget.child,
  );
}

/// The part of a [ChromeMenuAnchor]'s control that opens the menu on a held
/// press: after [holdDuration] it opens it, with the platform's long-press
/// feedback, and keeps the gesture, so the finger slides over the rows,
/// marking the one under it, and lifting it on a row chooses that row.
/// Lifting it past the rows leaves the menu open when it pins on a lift
/// (the glass look) and closes it when not (the classic look; see
/// [ChromeMenuAnchor.pinsOnLift]). A move past the touch
/// slop before the hold ends is a drag, not a press: nothing opens.
///
/// The press wins over [child]'s own tap once held, so the lift that ends
/// the gesture is no tap of the button.
class ChromeMenuTrigger extends StatelessWidget {
  /// A trigger around [child].
  const ChromeMenuTrigger({required this.child, super.key});

  /// How long a press is held to open the menu: the platform's long press
  /// (400 ms on Android). Pointer timing, which a motion speed does not
  /// stretch.
  static const Duration holdDuration = ChromeMenuTiming.hold;

  /// The control.
  final Widget child;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    gestures: {
      LongPressGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(duration: holdDuration),
            (recognizer) {
              // Looked up when the press acts, not here: the control may be
              // built where no anchor is (inside its own open menu).
              ChromeMenuAnchorState? anchor() =>
                  ChromeMenuAnchor.maybeOf(context);
              recognizer
                ..onLongPressStart = (_) {
                  if (anchor() case final anchor?) {
                    unawaited(anchor.open(byHold: true));
                  }
                }
                ..onLongPressMoveUpdate = (details) {
                  anchor()?.track(details.globalPosition);
                }
                ..onLongPressEnd = (_) {
                  anchor()?.release();
                }
                ..onLongPressCancel = () => anchor()?.untrack();
            },
          ),
    },
    child: child,
  );
}
