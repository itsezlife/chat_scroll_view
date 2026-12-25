import 'dart:async';

import 'package:chrome_foundation/src/backdrop/chrome_scrim.dart';
import 'package:chrome_foundation/src/backdrop/chrome_scrim_preset.dart';
import 'package:chrome_foundation/src/keyboard/surface_keyboard.dart';
import 'package:chrome_foundation/src/menu/overlay_back_button_listener.dart';
import 'package:chrome_foundation/src/motion/chrome_haptics.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/motion/peek_timing.dart';
import 'package:chrome_foundation/src/peek/peek_policy.dart';
import 'package:chrome_foundation/src/sheet/chrome_sheet_route.dart'
    show ChromeTextRoot;
import 'package:chrome_foundation/src/theme/chrome_overlay_scopes.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The host's handle on the **peeks** it opens: the one that is up, which
/// the host's back closes first ([dismiss]), and the one setting every peek
/// reads, [blursBackground].
///
/// A peek stands in the root overlay, outside any route, so a back the host
/// routes itself does not reach it: the host asks [dismiss] first and stops
/// there when it answers true.
///
/// One peek at a time: a new one replaces the one up when its policy says
/// so (`PeekPolicy.replacesOpen`) and is refused otherwise.
///
/// Created and disposed by the host, after the surfaces that use it.
base class PeekController {
  /// A controller with no peek up.
  PeekController();

  /// Whether the window under a peek is blurred (on by default); off, it is
  /// under the dim alone. Read as each peek opens: one setting for every
  /// peek, for a device the blur costs too much on.
  bool blursBackground = true;

  final ValueNotifier<bool> _$open = ValueNotifier<bool>(false);
  PeekSession<Object>? _$session;
  var _$disposed = false;

  /// Whether a peek is up (false once it starts to go).
  ValueListenable<bool> get isOpen => _$open;

  /// Whether [dispose] was called.
  bool get isDisposed => _$disposed;

  /// The host's back: steps the peek that is up back (a page of its menu,
  /// then the peek). True when a peek took it, refused or not.
  bool dismiss() {
    final session = _$session;
    if (session == null || !session.isOpen.value) return false;
    session.back();
    return true;
  }

  /// Takes the peek that is up away at once, and forgets it.
  @mustCallSuper
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$session?.cancel();
    _$session = null;
    _$open.dispose();
  }

  // Whether a peek of [policy] may open now.
  bool _accepts(PeekPolicy policy) {
    if (_$disposed) return false;
    final session = _$session;
    if (session == null) return true;
    final busy = switch (session.phase.value) {
      PeekPhase$Idle() => false,
      _ => true,
    };
    return !busy || policy.replacesOpen;
  }

  void _attach(PeekSession<Object> session) {
    if (_$disposed) return;
    final previous = _$session;
    _$session = session;
    if (previous != null && !identical(previous, session)) previous.cancel();
    _$open.value = true;
    void onOpen() {
      if (session.isOpen.value) return;
      session.isOpen.removeListener(onOpen);
      // A newer peek took over: it says whether one is up. A peek that
      // ends at once (an expand, a cancel) may have let go of the
      // controller already, as its phase went idle first.
      final current = _$session;
      if (current != null && !identical(current, session)) return;
      if (!_$disposed) _$open.value = false;
    }

    session.isOpen.addListener(onOpen);
    void onPhase() {
      if (session.phase.value is! PeekPhase$Idle) return;
      session.phase.removeListener(onPhase);
      if (identical(_$session, session)) _$session = null;
    }

    session.phase.addListener(onPhase);
  }
}

/// How a **peek** looks: where its content and menu stand and how they
/// move with the peek's one progress. The session plays the gesture, the
/// scrim, the clocks and the holds; the frame draws.
///
/// The card frame (`PeekCardFrame`) ships; a site draws its own by
/// extending this class (a content peek's sticker over its emoji line).
abstract class PeekFrame<S extends Object> {
  /// A frame.
  const PeekFrame();

  /// The open, close and expand.
  PeekMotion get motion;

  /// Whether [source] offers a menu.
  bool hasMenu(S source) => false;

  /// Whether the frame's menu plays a hide of its own that the peek waits
  /// for ([PeekView.menuHidden]) before it goes.
  bool get menuOutlastsClose => false;

  /// The peek over the scrim, filling the overlay.
  Widget build(BuildContext context, PeekView<S> view);
}

/// What a [PeekFrame] draws from, at one frame.
@immutable
final class PeekView<S extends Object> {
  const PeekView._({
    required this.session,
    required this.phase,
    required this.source,
    required this.progress,
    required this.closing,
    required this.offset,
    required this.pull,
    required this.expand,
    required this.menuShown,
  });

  /// The session, for the frame's commands.
  final PeekSession<S> session;

  /// Where the peek is.
  final PeekPhase phase;

  /// What the peek shows.
  final S source;

  /// The open's raw progress, 0 hidden to 1 up, linear in time.
  final double progress;

  /// Whether the peek is going.
  final bool closing;

  /// How far up the peek is drawn now (0 or less): the pull through its
  /// rubber band, or its settle once the menu is up.
  final double offset;

  /// How far up the finger pulled (0 or less), before any rubber band.
  final double pull;

  /// The expand's raw progress, 0 to 1, or null when not expanding.
  final double? expand;

  /// The open's eased value; may pass 1 on an overshooting open.
  double get value => session.frame.motion.valueOf(progress, closing: closing);

  /// Whether the peek's menu is up, or going with the peek.
  final bool menuShown;

  /// A tap on the content.
  void tapContent() => session._dispatch(const PeekTrigger.tapContent());

  /// A menu row was chosen: the peek closes, then [work] runs, after
  /// [delay] when one is given (a row whose work reorders what is under the
  /// peek waits for the card to leave).
  void choose(VoidCallback work, {Duration delay = Duration.zero}) =>
      session._choose(work, delay);

  /// The frame's menu finished its own hide ([PeekFrame.menuOutlastsClose]).
  void menuHidden() => session._menuHidden();

  /// Lets the frame take back first (a page of its menu): the handler
  /// answers true when it took it. Null gives it back.
  set backHandler(bool Function()? handler) => session._$frameBack = handler;
}

/// A **peek**: a source held under a finger, shown large over the window on
/// a scrim, perhaps with a menu, until it closes, a row is chosen or it
/// expands into the screen it previews. One at a time per
/// [PeekController].
///
/// The gesture is [PeekPolicy.step]'s table; this runtime plays its effects:
/// the root-overlay entry (under the opener's chrome scopes and a
/// `ChromeTextRoot`), the scrim, the open / close / expand clocks, the menu
/// timer, the content wait, haptics, the back, the metrics. The look is the
/// [PeekFrame]'s.
///
/// It mounts no feedback host: a chosen row closes the peek first, and its
/// work reports on the surface below, which the user sees again (think
/// §10.3, the last row: deliberate).
final class PeekSession<S extends Object> {
  PeekSession._({
    required S source,
    required this.policy,
    required this.frame,
    required this.controller,
    required S? Function(Offset global)? sourceAt,
    required Duration? Function(S source)? menuDelayOf,
    required VoidCallback? onClosing,
    required ValueChanged<S>? onExpand,
    required Offset? origin,
  }) : _$source = ValueNotifier(source),
       _sourceAt = sourceAt,
       _menuDelayOf = menuDelayOf,
       _onClosing = onClosing,
       _onExpand = onExpand,
       _origin = origin;

  /// Opens a peek of [source] over the window of [context], as the hold of
  /// a press on it elapsed (the opener's recognizer ran the hold), drawn by
  /// [frame] under [policy]'s rules. Null when [controller] refuses it (a
  /// peek is up and [policy] does not replace it).
  ///
  /// - [sourceAt]: the source under a global point, or null; how a peek that
  ///   slides follows the finger.
  /// - [scrim]: the scrim under the peek, or none; its still is left out
  ///   when [controller]'s `blursBackground` is off.
  /// - [stillWithMenu]: the still comes in with the menu (a content peek),
  ///   not with the peek.
  /// - [withMenu]: the menu comes up at once (a tap that shows a peek and
  ///   its actions); the open is not felt, the menu is.
  /// - [menuDelayOf]: the menu's own delay per source, in place of the
  ///   policy's; null for a source whose menu waits for the pin.
  /// - [origin]: where the press went down, for the slop.
  /// - [onClosing]: once, as the peek starts to go or is taken away (the
  ///   opener lets go of its holds).
  /// - [onExpand]: the expand is over; the site shows the full screen.
  /// - [onScrimPhase]: the scrim's phases, for the site's diagnostics.
  static PeekSession<S>? show<S extends Object>(
    BuildContext context, {
    required S source,
    required PeekPolicy policy,
    required PeekFrame<S> frame,
    S? Function(Offset global)? sourceAt,
    PeekController? controller,
    ChromeScrimPreset? scrim,
    bool stillWithMenu = false,
    bool withMenu = false,
    Duration? Function(S source)? menuDelayOf,
    Offset? origin,
    VoidCallback? onClosing,
    ValueChanged<S>? onExpand,
    ValueChanged<ChromeScrimPhase>? onScrimPhase,
  }) {
    if (controller != null && !controller._accepts(policy)) return null;
    final overlay = Overlay.of(context, rootOverlay: true);
    final scopes = ChromeOverlayScopes.capture(context);
    // The peek closes the keyboard and gives none back (think §10.2), unless
    // it stands over a panel that replaced the keyboard.
    if (policy.closesKeyboard) SurfaceKeyboard.letGo();
    final session = PeekSession<S>._(
      source: source,
      policy: policy,
      frame: frame,
      controller: controller,
      sourceAt: sourceAt,
      menuDelayOf: menuDelayOf,
      onClosing: onClosing,
      onExpand: onExpand,
      origin: origin,
    );
    // The scrim takes its still now, between frames, before the peek
    // paints: the window it shows is held from here on.
    if (scrim != null) {
      final blurs = controller?.blursBackground ?? true;
      session._scrim = ChromeScrimController(
        context,
        preset: blurs ? scrim : _withoutStill(scrim),
        showStill: !stillWithMenu,
        onPhase: onScrimPhase,
        onDismiss: (by) => session._dispatch(switch (by) {
          ChromeScrimDismissal.back => const PeekTrigger.back(),
          _ => const PeekTrigger.tapOutside(),
        }),
      );
    }
    session
      .._stillWithMenu = stillWithMenu
      .._backDispatcher = Router.maybeOf(context)?.backButtonDispatcher;
    final ownsBack = !(scrim?.closesOnBack ?? false);
    if (ownsBack) {
      final page = ModalRoute.of(context);
      final pop = _PeekPopEntry(session);
      page?.registerPopEntry(pop);
      session._unregisterPop = () {
        page?.unregisterPopEntry(pop);
        pop.dispose();
      };
    }
    session._entry = OverlayEntry(
      // In the text fields' tap group: a press that closes the peek is not
      // a press outside a composer.
      builder: (context) => scopes.wrap(
        ChromeTextRoot(
          child: TextFieldTapRegion(
            child: _PeekOverlay<S>(session: session, ownsBack: ownsBack),
          ),
        ),
      ),
    );
    overlay.insert(session._entry!);
    controller?._attach(session);
    session._dispatch(const PeekTrigger.press());
    session._dispatch(const PeekTrigger.holdElapsed(), withMenu: withMenu);
    if (withMenu) {
      session._scheduleMenu(PeekTiming.instantMenu);
    } else {
      session._scheduleMenuFor(source);
    }
    return session;
  }

  // The preset with no still: the dim alone, nothing captured.
  static ChromeScrimPreset _withoutStill(ChromeScrimPreset preset) =>
      ChromeScrimPreset(
        name: preset.name,
        dimDark: preset.dimDark,
        dimLight: preset.dimLight,
        dimOpacity: preset.dimOpacity,
        dimFade: preset.dimFade,
        stillFade: preset.stillFade,
        dimFadeOut: preset.dimFadeOut,
        stillFadeOut: preset.stillFadeOut,
        closeOn: preset.closeOn,
        closesOnEscape: preset.closesOnEscape,
        closesOnBack: preset.closesOnBack,
      );

  /// The rules.
  final PeekPolicy policy;

  /// The look.
  final PeekFrame<S> frame;

  /// The host's handle, if any.
  final PeekController? controller;

  final ValueNotifier<S> _$source;
  final S? Function(Offset global)? _sourceAt;
  final Duration? Function(S source)? _menuDelayOf;
  final VoidCallback? _onClosing;
  final ValueChanged<S>? _onExpand;
  final Offset? _origin;
  final ValueNotifier<PeekPhase> _$phase = ValueNotifier(
    const PeekPhase.idle(),
  );
  final ValueNotifier<bool> _$open = ValueNotifier(true);
  final ValueNotifier<bool> _$previewing = ValueNotifier(true);
  // How far up the peek is drawn (0 or less).
  final ValueNotifier<double> _$offset = ValueNotifier(0);
  final _$changes = _PeekChanges();

  ChromeScrimController? _scrim;
  bool _stillWithMenu = false;
  BackButtonDispatcher? _backDispatcher;
  OverlayEntry? _entry;
  VoidCallback? _unregisterPop;
  bool Function()? _$frameBack;
  Timer? _$menuTimer;
  Timer? _$readyTimer;
  Offset? _$last;
  double _$pull = 0;
  bool _$started = false;
  bool _$closingTold = false;
  bool _$menuGone = true;
  // Whether the menu is drawn: from its showing until a swap, or until the
  // peek has gone.
  bool _$menuShown = false;
  bool _$closeOver = false;

  /// Where the peek is in [PeekPolicy.step]'s table.
  ValueListenable<PeekPhase> get phase => _$phase;

  /// What the peek shows, told as it follows the finger to another source.
  ValueListenable<S> get source => _$source;

  /// Whether the peek is up: false from the moment it starts to go.
  ValueListenable<bool> get isOpen => _$open;

  /// Whether the content is still a preview: true until an expand is over.
  /// The content reads it (a chat sends no read marks while it is true).
  ValueListenable<bool> get isPreviewing => _$previewing;

  // --- The gesture ----------------------------------------------------------

  /// The held finger moved to [global].
  void update(Offset global) {
    if (policy.slidesBetweenSources) {
      final next = _sourceAt?.call(global);
      if (next != null && next != _$source.value) {
        if (_dispatch(const PeekTrigger.sourceChanged())) {
          _$source.value = next;
          _scheduleMenuFor(next);
          _$changes.notify();
        }
        return;
      }
    }
    // A pull counts from the first move made once the peek is up and has no
    // menu: moves before it (while it comes up) are not a pull.
    final pulls = switch (_$phase.value) {
      PeekPhase$Peeking(up: true, menu: false) => true,
      _ => false,
    };
    final last = pulls ? (_$last ?? global) : global;
    if (pulls) _$last = global;
    _dispatch(
      PeekTrigger.move(
        delta: global - last,
        distance: (global - (_origin ?? global)).distance,
      ),
    );
  }

  /// The held finger lifted.
  void end() => _dispatch(const PeekTrigger.lift());

  /// The gesture was interrupted, or the opener went: the peek goes at
  /// once.
  void cancel() => _dispatch(const PeekTrigger.cancel());

  /// Closes the peek, menu and all.
  void close() => _dispatch(const PeekTrigger.close());

  /// The back: a page of the menu first, then the peek (refused while a
  /// guarded peek comes up).
  void back() {
    if (_$phase.value.isLive && (_$frameBack?.call() ?? false)) return;
    _dispatch(const PeekTrigger.back());
  }

  /// The content drew its first frame: a peek that waits for it opens.
  void ready() => _dispatch(const PeekTrigger.ready());

  // --- The table ------------------------------------------------------------

  // Plays [trigger] through the policy; true unless it was refused or
  // changed nothing.
  bool _dispatch(PeekTrigger trigger, {bool withMenu = false}) {
    final from = _$phase.value;
    if (from is PeekPhase$Idle && trigger is! PeekTrigger$Press) return false;
    final step = policy.step(
      from,
      trigger,
      hasMenu: frame.hasMenu(_$source.value),
    );
    _$phase.value = step.phase;
    switch (step.effect) {
      case PeekEffect$None() || PeekEffect$Refuse() || PeekEffect$StartHold():
        break;
      case PeekEffect$Show():
        if (policy.haptics && !withMenu) unawaited(ChromeHaptics.longPress());
        if (step.phase case PeekPhase$Opening(ready: false)) {
          _$readyTimer = Timer(
            policy.waitsForReady ?? Duration.zero,
            () => _dispatch(const PeekTrigger.ready()),
          );
        } else {
          _$started = true;
        }
      case PeekEffect$StartOpen():
        _$readyTimer?.cancel();
        _$started = true;
      case PeekEffect$Swap():
        _$menuTimer?.cancel();
        _$menuShown = false;
        _$menuGone = true;
        _$pull = 0;
        _$offset.value = 0;
        if (_stillWithMenu) _scrim?.hideStill();
        if (policy.haptics) unawaited(HapticFeedback.selectionClick());
      case PeekEffect$Track(:final pull):
        _$pull = pull;
        _$offset.value = policy.pull.visible(pull);
      case PeekEffect$ShowMenu(:final pull):
        _$menuTimer?.cancel();
        if (pull != 0) {
          _$pull = pull;
          _$offset.value = policy.pull.visible(pull);
        }
        _$menuGone = false;
        _$menuShown = true;
        if (_stillWithMenu) _scrim?.showStill();
        if (policy.haptics) unawaited(HapticFeedback.vibrate());
      case PeekEffect$Expand(:final pull):
        _$pull = pull;
        _$offset.value = policy.pull.visible(pull);
        _stopTimers();
        if (policy.haptics) unawaited(HapticFeedback.selectionClick());
      case PeekEffect$Expanded():
        _$previewing.value = false;
        _tellClosing();
        _scrim?.cancel();
        _onExpand?.call(_$source.value);
        _remove();
      case PeekEffect$Choose() || PeekEffect$Close():
        _startClose();
      case PeekEffect$Remove():
        if (trigger is PeekTrigger$Cancel) _scrim?.cancel();
        _tellClosing();
        _remove();
    }
    if (step.phase.menuShown) _$menuShown = true;
    _$changes.notify();
    return switch (step.effect) {
      PeekEffect$Refuse() => false,
      PeekEffect$None() => step.phase != from,
      _ => true,
    };
  }

  void _choose(VoidCallback work, Duration delay) {
    if (!_dispatch(const PeekTrigger.choose())) return;
    if (delay == Duration.zero) {
      work();
    } else {
      Timer(delay, work);
    }
  }

  // --- The menu -------------------------------------------------------------

  void _scheduleMenuFor(S source) {
    _$menuTimer?.cancel();
    final delay = switch (_menuDelayOf) {
      final of? => of(source),
      null => policy.menuDelay,
    };
    if (delay != null && frame.hasMenu(source)) _scheduleMenu(delay);
  }

  void _scheduleMenu(Duration delay) {
    _$menuTimer?.cancel();
    _$menuTimer = Timer(
      delay,
      () => _dispatch(const PeekTrigger.menuDelayElapsed()),
    );
  }

  // --- The going ------------------------------------------------------------

  void _startClose() {
    _stopTimers();
    if (!frame.menuOutlastsClose) _$menuGone = true;
    _tellClosing();
    _scrim?.close();
    _$open.value = false;
  }

  void _menuHidden() {
    _$menuGone = true;
    _goneIfOver();
  }

  void _closeAnimationOver() {
    _$closeOver = true;
    _goneIfOver();
  }

  void _goneIfOver() {
    if (_$closeOver && _$menuGone) {
      _dispatch(const PeekTrigger.animationEnd());
    }
  }

  void _tellClosing() {
    if (_$closingTold) return;
    _$closingTold = true;
    _onClosing?.call();
  }

  void _stopTimers() {
    _$menuTimer?.cancel();
    _$readyTimer?.cancel();
  }

  void _remove() {
    _stopTimers();
    if (_$open.value) _$open.value = false;
    _unregisterPop?.call();
    _unregisterPop = null;
    _entry?.remove();
    _entry?.dispose();
    // Removing the entry removes the scrim, which lets go of its still if
    // its fade out has not already.
    _entry = null;
  }
}

final class _PeekChanges extends ChangeNotifier {
  void notify() => notifyListeners();
}

/// The peek's claim on its opener's back: while the peek is up the page
/// may not pop, and a back steps the peek back.
final class _PeekPopEntry extends PopEntry<Object?> {
  _PeekPopEntry(this.session);

  final PeekSession<Object> session;
  final ValueNotifier<bool> _$canPop = ValueNotifier<bool>(false);

  @override
  ValueListenable<bool> get canPopNotifier => _$canPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (!didPop) session.back();
  }

  void dispose() => _$canPop.dispose();
}

class _PeekOverlay<S extends Object> extends StatefulWidget {
  const _PeekOverlay({required this.session, required this.ownsBack});

  final PeekSession<S> session;
  final bool ownsBack;

  @override
  State<_PeekOverlay<S>> createState() => _PeekOverlayState<S>();
}

class _PeekOverlayState<S extends Object> extends State<_PeekOverlay<S>>
    with TickerProviderStateMixin {
  late final AnimationController _$show = AnimationController(vsync: this);
  late final AnimationController _$settle = AnimationController(vsync: this);
  late final AnimationController _$expand = AnimationController(vsync: this);
  Size? _$window;
  bool _$built = false;
  bool _$forwarded = false;
  bool _$reversed = false;

  PeekSession<S> get _session => widget.session;

  // Read with the scopes, not from a notification: a peek cancelled while
  // its opener unmounts is told so with its element going.
  ChromeMotionData _motionData = ChromeMotionData.standard;

  @override
  void initState() {
    super.initState();
    _session._$changes.addListener(_onChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionData =
        ChromeMotionScope.maybeOf(context) ?? ChromeMotionData.standard;
    final window = MediaQuery.maybeSizeOf(context);
    final was = _$window;
    _$window = window;
    if (!_$built) {
      // The first build: the clocks start from the motion the scopes give.
      _$built = true;
      _sync();
    } else if (was != null && window != null && was != window) {
      _session._dispatch(const PeekTrigger.metricsChanged());
    }
  }

  @override
  void dispose() {
    _session._$changes.removeListener(_onChanged);
    _$show.dispose();
    _$settle.dispose();
    _$expand.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted || _session._$phase.value is PeekPhase$Idle) return;
    _sync();
    setState(() {});
  }

  // Drives the clocks toward what the session's phase wants.
  void _sync() {
    final session = _session;
    final motion = session.frame.motion;
    final speed = _motionData.speed;
    final phase = session._$phase.value;
    if (session._$started && !_$forwarded && phase is! PeekPhase$Closing) {
      _$forwarded = true;
      _$show.duration = motion.open.withSpeed(speed).duration;
      unawaited(
        _$show.forward().whenComplete(() {
          if (!mounted || _session._$phase.value is PeekPhase$Closing) return;
          _session._dispatch(const PeekTrigger.animationEnd());
        }),
      );
    }
    switch (phase) {
      case PeekPhase$Closing() when !_$reversed:
        _$reversed = true;
        _$show.reverseDuration = motion.close.withSpeed(speed).duration;
        unawaited(
          _$show.reverse().whenComplete(() {
            if (mounted) _session._closeAnimationOver();
          }),
        );
      case PeekPhase$Expanding() when !_$expand.isAnimating:
        final expand = motion.expand;
        if (expand == null) {
          _session._dispatch(const PeekTrigger.animationEnd());
          break;
        }
        _$expand.duration = expand.withSpeed(speed).duration;
        unawaited(
          _$expand.forward(from: 0).whenComplete(() {
            if (mounted) _session._dispatch(const PeekTrigger.animationEnd());
          }),
        );
      case PeekPhase$Peeking(menu: true) || PeekPhase$Pinned(menu: true)
          when session._$offset.value != 0 && !_$settle.isAnimating:
        _settlePull();
      case _:
        break;
    }
  }

  // A pulled peek goes back to rest once its menu is up.
  void _settlePull() {
    final start = _session._$offset.value;
    final spec = PeekMotion.pullSettle.withSpeed(_motionData.speed);
    _$settle.duration = spec.duration;
    final eased = CurvedAnimation(parent: _$settle, curve: spec.curve);
    void follow() => _session._$offset.value = start * (1 - eased.value);
    _$settle.addListener(follow);
    unawaited(
      _$settle.forward(from: 0).whenComplete(() {
        _$settle.removeListener(follow);
        eased.dispose();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    Widget peek = AnimatedBuilder(
      animation: Listenable.merge([
        _$show,
        _$expand,
        session._$source,
        session._$offset,
      ]),
      builder: (context, _) {
        final phase = session._$phase.value;
        final view = PeekView<S>._(
          session: session,
          phase: phase,
          source: session._$source.value,
          progress: _$show.value,
          closing: phase is PeekPhase$Closing,
          offset: session._$offset.value,
          pull: session._$pull,
          expand: phase is PeekPhase$Expanding ? _$expand.value : null,
          menuShown: session._$menuShown,
        );
        final scrim = session._scrim;
        return Stack(
          fit: StackFit.expand,
          children: [
            // The still and the dim, each on its clock, once the peek
            // comes up; a press on them closes the peek. Under the frame,
            // not around it: a frame's menu may outlast the scrim's fade,
            // and a done scrim draws nothing over it.
            if (scrim != null && session._$started)
              ChromeScrim(controller: scrim, child: const SizedBox.shrink())
            else if (scrim == null)
              Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) =>
                    session._dispatch(const PeekTrigger.tapOutside()),
              ),
            session.frame.build(context, view),
          ],
        );
      },
    );
    final phase = session._$phase.value;
    // A guarded peek takes no input while it comes up, and lets none
    // through: the press is refused, not handed to what is under it.
    final guarded = session.policy.guardsOpening && phase is PeekPhase$Opening;
    peek = AbsorbPointer(absorbing: guarded, child: peek);
    peek = IgnorePointer(ignoring: !session._$open.value, child: peek);
    if (widget.ownsBack) {
      peek = OverlayBackButtonListener(
        parentDispatcher: session._backDispatcher,
        onBackButtonPressed: () async {
          if (!session._$open.value) return false;
          session.back();
          return true;
        },
        child: peek,
      );
    }
    return peek;
  }
}
