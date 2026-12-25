import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/debug/attach_log.dart';
import 'package:attach_sheet/src/debug/attach_send_op.dart';
import 'package:attach_sheet/src/edit/attach_editor.dart';
import 'package:attach_sheet/src/host/attach_sheet_host.dart';
import 'package:attach_sheet/src/limits/attach_capabilities.dart';
import 'package:attach_sheet/src/page/attach_page.dart';
import 'package:attach_sheet/src/page/attach_pages_sheet.dart';
import 'package:attach_sheet/src/policy/attach_sheet_policy.dart';
import 'package:attach_sheet/src/sheet/attach_outcome.dart';
import 'package:attach_sheet/src/sheet/attach_sheet_scroll_controller.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/widgets.dart' hide RichText;
import 'package:mpx_ui/mpx_ui.dart' show ViewerBackdropZoom;
import 'package:viewport_scroll/engine.dart';

/// Builds the sheet's content: the page, over the sheet's [scrollController]
/// (also the `PrimaryScrollController` below the sheet).
typedef AttachSheetContentBuilder =
    Widget Function(BuildContext context, ScrollController scrollController);

/// The **attach sheet**: the mobile container a user picks media and files
/// to send from.
///
/// Owns the window: the scrim, the sheet's geometry and its motion (open,
/// close, drag, expand, collapse, dismiss), the discard guard and the
/// keyboard hand-off, each by its [policy]. The content is the page's: it
/// scrolls on the sheet's scroll controller, so one drag both moves the
/// sheet and scrolls the page. A [bottomBar] stays at the bottom edge while
/// the sheet moves above it.
///
/// Open one with its pages and tab bar by [AttachSheet.show], or around
/// any content by [AttachSheet.showContent]; it closes with an
/// [AttachOutcome].
class AttachSheet extends StatefulWidget {
  /// A sheet over [selection], laid out and moved by [policy].
  const AttachSheet({
    required this.policy,
    required this.selection,
    required this.builder,
    required this.onClosed,
    this.host = const AttachSheetHost(),
    this.opening = const AttachSheetOpening(),
    this.header,
    this.bottomBar,
    this.bottomBarHoldsKeyboard = false,
    super.key,
  });

  /// Geometry, motion, gestures and the discard rule.
  final AttachSheetPolicy policy;

  /// The open's attach selection; a non-empty one asks before closing.
  final AttachSelection selection;

  /// The content: the page.
  final AttachSheetContentBuilder builder;

  /// Called once the sheet has finished closing.
  final ValueChanged<AttachOutcome> onClosed;

  /// What the sheet tells its host and asks of it.
  final AttachSheetHost host;

  /// What the host knew at open.
  final AttachSheetOpening opening;

  /// The `RouteSettings.name` of the route [show] and [showContent] push.
  ///
  /// A host that pauses its animations under modal routes tells the sheet
  /// apart by it: the sheet plays its own content (the caption's panel,
  /// inline content in the caption), so only what is under it pauses.
  static const String routeName = 'attach_sheet';

  /// The header that fades in while the sheet is pinned at the top (on a
  /// policy with a header fade); null for none.
  final Widget? header;

  /// The bar at the bottom edge (tabs, caption and send).
  final Widget? bottomBar;

  /// Whether [bottomBar] holds the soft keyboard's place itself (a caption
  /// dock under it): it then stands at the screen's bottom, not on the
  /// keyboard's inset, and the page keeps clear of the bar alone.
  final bool bottomBarHoldsKeyboard;

  /// Pushes a sheet of [pages] over [context]'s navigator, with the tab
  /// bar at the bottom (the attach panel in its place while something is
  /// selected) and each page's header items in the pinned header, and
  /// completes with its outcome; [AttachOutcome.cancelled] when it is
  /// removed some other way.
  ///
  /// [initialCaption] is the composer's text, moved into the caption; a
  /// cancel returns the caption as it is then. [optionStore] remembers the
  /// send options per the selection's attach policy. [capabilities] are
  /// the chat's rights, applied over the selection's limits while the sheet
  /// is up (`AttachCapabilities`). [editor] edits photos in the pages'
  /// viewers; the host disposes it once what was sent is journaled.
  static Future<AttachOutcome> show(
    BuildContext context, {
    required AttachSheetPolicy policy,
    required AttachSelection selection,
    required AttachPageRegistry pages,
    AttachSheetHost host = const AttachSheetHost(),
    AttachSheetOpening opening = const AttachSheetOpening(),
    RichText initialCaption = RichText.empty,
    SendOptionStore? optionStore,
    AttachCapabilities? capabilities,
    AttachEditor? editor,
  }) async {
    final outcome = await Navigator.of(context).push(
      _attachSheetRoute(
        builder: (context) => AttachPagesSheet(
          policy: policy,
          selection: selection,
          pages: pages,
          host: host,
          opening: opening,
          initialCaption: initialCaption,
          optionStore: optionStore,
          capabilities: capabilities,
          editor: editor,
          onClosed: (outcome) => _closeRoute(context, outcome),
        ),
      ),
    );
    return outcome ?? const AttachOutcome.cancelled();
  }

  /// Pushes a sheet around [builder]'s content (no pages, no tabs) and
  /// completes with its outcome; [AttachOutcome.cancelled] when it is
  /// removed some other way.
  static Future<AttachOutcome> showContent(
    BuildContext context, {
    required AttachSheetPolicy policy,
    required AttachSelection selection,
    required AttachSheetContentBuilder builder,
    AttachSheetHost host = const AttachSheetHost(),
    AttachSheetOpening opening = const AttachSheetOpening(),
    Widget? header,
    Widget? bottomBar,
  }) async {
    final navigator = Navigator.of(context);
    final outcome = await navigator.push(
      _attachSheetRoute(
        builder: (context) => AttachSheet(
          policy: policy,
          selection: selection,
          builder: builder,
          host: host,
          opening: opening,
          header: header,
          bottomBar: bottomBar,
          onClosed: (outcome) => _closeRoute(context, outcome),
        ),
      ),
    );
    return outcome ?? const AttachOutcome.cancelled();
  }

  @override
  State<AttachSheet> createState() => _AttachSheetState();
}

/// The handle to a showing sheet, for its content and bars:
/// `AttachSheetController.of(context)`.
abstract interface class AttachSheetController {
  /// The controller of the sheet above [context].
  static AttachSheetController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_AttachSheetScope>();
    assert(scope != null, 'No AttachSheet above this context.');
    return scope!.controller;
  }

  /// The controller of the sheet above [context], or null outside a sheet
  /// (a panel in a viewer or a confirm box).
  static AttachSheetController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_AttachSheetScope>()
      ?.controller;

  /// The sheet's top edge from the top of the screen, as it moves.
  ValueListenable<double> get top;

  /// Whether the sheet is at its top.
  bool get isExpanded;

  /// The pinned bar's presence, 0 to 1: it fades in as the sheet reaches
  /// its top and out as it leaves (the policy's `headerFade`); always 0 on
  /// a policy without one.
  ValueListenable<double> get pinned;

  /// How much a page's header covers the grabber, 0 to 1: the grabber fades
  /// by its complement, as a header's words fade in over its line. Null
  /// for none.
  set grabberCover(ValueListenable<double>? value);

  /// How far a page's header grows the sheet upward, in logical pixels:
  /// the sheet's edge stands that much above its top while its content
  /// holds still (the grid does not move as a header's band grows over
  /// it). Never above the sheet's expanded top. Null for none.
  set topExtension(ValueListenable<double>? value);

  /// Whether a tap on the scrim above the sheet dismisses it (a page turns
  /// it off while its camera is open).
  bool get dismissesOnTapAbove;
  set dismissesOnTapAbove(bool value);

  /// Whether drags move the sheet (a page turns it off for a gesture of its
  /// own).
  bool get panEnabled;
  set panEnabled(bool value);

  /// The resting top in place of the policy's (a page's top offset); null
  /// for the policy's. A sheet at rest moves to the new one.
  set restTop(double? value);

  /// Asked before the sheet closes, ahead of the discard guard; false keeps
  /// it open. Null for none.
  set dismissGuard(Future<bool> Function()? value);

  /// A new scroll controller sharing the sheet's drag, for one more page;
  /// the caller disposes it.
  ScrollController createScrollController();

  /// Raises the sheet to its top.
  Future<void> expand();

  /// Lowers the sheet to its resting height.
  Future<void> collapse();

  /// Moves the sheet to its top ([expanded]) or its resting height on
  /// [spring] (the policy's expand motion when null): a page switch takes
  /// the sheet to the height the new page had.
  Future<void> settle({required bool expanded, SpringDescription? spring});

  /// The top at the sheet's top ([expanded]) or at rest.
  double topOf({required bool expanded});

  /// Puts the sheet's top at [value] at once, stopping its motion: a page
  /// switch drawing the sheet's move frame by frame. With [movesBar] false
  /// the bottom bar stays where it rests (a switch moves the pages, not
  /// the tabs) until the sheet next moves otherwise.
  void jumpTop(double value, {bool movesBar = true});

  /// Closes the sheet, asking the discard question first when the
  /// selection is not empty.
  Future<void> requestDismiss();

  /// Closes the sheet with [outcome], without asking.
  Future<void> close(AttachOutcome outcome);
}

class _AttachSheetScope extends InheritedWidget {
  const _AttachSheetScope({required this.controller, required super.child});

  final AttachSheetController controller;

  @override
  bool updateShouldNotify(_AttachSheetScope oldWidget) =>
      !identical(controller, oldWidget.controller);
}

class _AttachSheetState extends State<AttachSheet>
    with TickerProviderStateMixin
    implements AttachSheetDrive, AttachSheetController {
  late final AnimationController _$top = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _$dim = AnimationController(vsync: this);
  late final AnimationController _$header = AnimationController(vsync: this);

  // The morph out of the attach button: 0 at the button, 1 at the sheet.
  late final AnimationController _$morphPosition =
      AnimationController.unbounded(vsync: this, value: 1);
  late final AnimationController _$morphBounds = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );
  late final AnimationController _$morphCorners = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );
  late final AnimationController _$morphContent = AnimationController(
    vsync: this,
    value: 1,
  );
  bool _morphing = false;

  // How tall the bottom bar is, safe area included: the content's bottom
  // padding, so a page's last row scrolls clear of it.
  final ValueNotifier<double> _$barExtent = ValueNotifier(0);
  late final AttachSheetScrollController _$scroll = AttachSheetScrollController(
    this,
  );

  // Geometry of the last layout.
  Size _size = Size.zero;
  double _collapsedTop = 0;
  double _expandedTop = 0;
  // The highest the edge goes: the expanded top less the policy's bleed.
  double _floorTop = 0;
  Rect? _card;
  AttachSheetFloat? _float;
  // The keyboard the sheet answers to: a keyboard raised inside it (a
  // focused field), not the host's.
  double _keyboard = 0;
  bool get _keyboardUp => _keyboard > 0;

  // The inset the host's keyboard still holds as it goes down, or null once
  // it has gone. The sheet takes the host's place, so the host's keyboard
  // closes as the sheet opens. Read as the sheet's own, it raised the rest
  // over the window above it and pulled the opening sheet up to that rest at
  // once, so the open never animated. The host's keyboard only goes down:
  // the inset counts again once it reaches zero, or when it rises (a field
  // in the sheet raising its keyboard). Infinite until the first layout, so
  // whatever inset that layout sees is the host's.
  double? _$hostKeyboard = double.infinity;

  double _sheetKeyboard(double inset) {
    if (_$hostKeyboard case final host? when inset > 0 && inset <= host) {
      _$hostKeyboard = inset;
      return 0;
    }
    _$hostKeyboard = null;
    return inset;
  }

  double _statusBar = 0;
  double _devicePixelRatio = 1;
  ChromeMotionSpeed _speed = ChromeMotionSpeed.normal;

  // Lifecycle.
  bool _opened = false;
  bool _closing = false;
  bool _asking = false;
  Curve _dimCurve = Curves.linear;
  Timer? _$dimDelay;

  // The drag in progress.
  bool _$sheetMoved = false;
  // A drag of the sheet's is under way (its start to its release).
  bool _$sheetDragging = false;
  bool _$startedExpanded = false;
  bool _$discardPending = false;

  @override
  bool dismissesOnTapAbove = true;

  @override
  bool panEnabled = true;

  double? _$restTop;

  @override
  set restTop(double? value) {
    if (_$restTop == value) return;
    final atRest =
        _opened && !_closing && (_$top.value - _collapsedTop).abs() < 0.5;
    _$restTop = value;
    if (!mounted) return;
    setState(() {});
    if (atRest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_moveTo(_collapsedTop, _policy.expandMotion));
      });
    }
  }

  Future<bool> Function()? _$dismissGuard;

  @override
  set dismissGuard(Future<bool> Function()? value) => _$dismissGuard = value;

  @override
  ScrollController createScrollController() =>
      AttachSheetScrollController(this);

  AttachSheetPolicy get _policy => widget.policy;

  @override
  void initState() {
    super.initState();
    _$top.addListener(_syncHeader);
    FocusManager.instance.addListener(_logFocus);
    _logFocus();
  }

  FocusNode? _loggedFocus;

  // Every primary focus change while the sheet is up, with the node's label
  // and the widget it belongs to.
  void _logFocus() {
    final focus = FocusManager.instance.primaryFocus;
    if (identical(focus, _loggedFocus)) return;
    _loggedFocus = focus;
    final route = switch (focus?.context) {
      final context? => ModalRoute.of(context),
      null => null,
    };
    AttachLog.log(
      AttachLog.focus,
      'primary: ${focus == null ? 'none' : '${focus.debugLabel ?? focus.runtimeType} '
                '(${focus.context?.widget.runtimeType})'}'
      ' in route ${route?.settings.name ?? route?.runtimeType ?? '-'}'
      '${route == null ? '' : ' (current ${route.isCurrent}, gesture '
                '${route.navigator?.userGestureInProgress ?? false}, '
                'animation ${route.animation?.status.name})'}'
      ', can focus ${focus?.canRequestFocus}',
    );
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_logFocus);
    _$dimDelay?.cancel();
    _$scroll.dispose();
    _$barExtent.dispose();
    _$top.dispose();
    _$dim.dispose();
    _$header.dispose();
    _$cover.dispose();
    _$extension.dispose();
    _$morphPosition.dispose();
    _$morphBounds.dispose();
    _$morphCorners.dispose();
    _$morphContent.dispose();
    super.dispose();
  }

  // --- Controller ---

  @override
  ValueListenable<double> get top => _$top;

  @override
  bool get isExpanded => _$top.value <= _expandedTop + 0.5;

  @override
  ValueListenable<double> get pinned => _$header;

  // What covers the grabber (a page header's words), and its listener.
  final ValueNotifier<ValueListenable<double>?> _$cover = ValueNotifier(null);
  static const ValueListenable<double> _uncovered = _Zero();

  // What grows the sheet upward (a page header's band).
  final ValueNotifier<ValueListenable<double>?> _$extension = ValueNotifier(
    null,
  );
  ValueListenable<double>? _pendingExtension;
  bool _extensionPending = false;

  @override
  set topExtension(ValueListenable<double>? value) {
    _pendingExtension = value;
    if (_extensionPending) return;
    _extensionPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _extensionPending = false;
      if (mounted) _$extension.value = _pendingExtension;
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  // A header sets it while it builds: the sheet takes it after the frame.
  ValueListenable<double>? _pendingCover;
  bool _coverPending = false;

  @override
  set grabberCover(ValueListenable<double>? value) {
    _pendingCover = value;
    if (_coverPending) return;
    _coverPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _coverPending = false;
      if (mounted) _$cover.value = _pendingCover;
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Future<void> expand() => _moveTo(_expandedTop, _policy.expandMotion);

  @override
  Future<void> collapse() => _moveTo(_collapsedTop, _policy.expandMotion);

  @override
  Future<void> settle({required bool expanded, SpringDescription? spring}) {
    if (!_opened || _closing) return Future.value();
    return _moveTo(expanded ? _expandedTop : _collapsedTop, switch (spring) {
      final spring? => AttachSheetMotion.spring(spring),
      null => _policy.expandMotion,
    });
  }

  @override
  double topOf({required bool expanded}) =>
      expanded ? _expandedTop : _collapsedTop;

  @override
  void jumpTop(double value, {bool movesBar = true}) {
    if (!_opened || _closing) return;
    _$top.stop();
    _barStill = !movesBar;
    _$top.value = value;
  }

  // Whether the bottom bar stays at its rest while the top moves: a page
  // switch's drop is the pages', not the bar's.
  var _barStill = false;

  @override
  Future<void> requestDismiss() async {
    if (_closing || _asking) return;
    if (_$dismissGuard case final guard?) {
      _asking = true;
      final leave = await guard();
      _asking = false;
      if (!mounted || !leave) return;
    }
    if (widget.selection.isNotEmpty) {
      _asking = true;
      final drop = await widget.host.confirmDiscard(
        context,
        _policy.discardWording,
      );
      _asking = false;
      if (!mounted || !drop) return;
    }
    await close(const AttachOutcome.cancelled());
  }

  @override
  Future<void> close(AttachOutcome outcome, {double velocity = 0}) async {
    if (_closing) return;
    _closing = true;
    // A close asked from under a surface that hides the sheet (a send in
    // the camera's viewer, over the full-screen camera) closes the surfaces
    // over it first: hidden, the sheet's motion does not tick, so its close
    // would wait for the user to leave them by hand, and the send with it.
    // A surface the sheet shows through (the library's viewer) stays while
    // the sheet closes under it, and goes with the sheet's route.
    final covered = _popAboveWhenHidden();
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.attach,
      AttachSendOp.sheetClosing,
      fields: () => {
        'outcome': switch (outcome) {
          AttachOutcome$Send() => 'send',
          AttachOutcome$Cancelled() => 'cancelled',
          AttachOutcome$Custom() => 'custom',
        },
        'covered': covered,
      },
    );
    // Every close takes the keyboard down as it starts (a focused caption
    // in the sheet's route).
    FocusScope.of(context).unfocus();
    _$dimDelay?.cancel();
    final dimOut = _policy.dimOut.withSpeed(_speed);
    _dimCurve = dimOut.curve;
    unawaited(_$dim.animateBack(0, duration: dimOut.duration));
    if (velocity == 0 && _morph != null && !_speed.isInstant) {
      await _morphBack(_morph!);
    } else {
      final media = MediaQuery.of(context);
      final end = _card == null
          ? _policy.closeTo(
              _size,
              _$top.value,
              keyboard: _keyboard,
              bottom: media.viewPadding.bottom,
            )
          : _size.height;
      final motion = velocity == 0
          ? _policy.closeMotion
          : _policy.settleMotion(AttachSheetRelease.dismiss);
      // Out of sight once its drawn edge (a page header's growth over the
      // top counted) is below the bottom edge.
      final grown = math.max(0, _$extension.value?.value ?? 0);
      await _moveTo(
        end,
        motion,
        velocity: velocity,
        hiddenAt: _size.height + grown,
      );
    }
    if (!mounted) return;
    final opening = widget.opening;
    final host = widget.host;
    host.closed(opening);
    if ((_policy.keyboardReopenDelay, opening.keyboardWasUp) case (
      final delay?,
      true,
    )) {
      Timer(delay, host.restoreKeyboard);
    }
    widget.onClosed(outcome);
  }

  // Pops every route over the sheet's own while one of them hides it (its
  // tickers are off); answers how many it popped.
  int _popAboveWhenHidden() {
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) return 0;
    if (TickerMode.getValuesNotifier(context).value.enabled) return 0;
    var covered = 0;
    Navigator.of(context).popUntil((r) {
      if (identical(r, route)) return true;
      covered++;
      return false;
    });
    return covered;
  }

  // --- Motion ---

  /// Moves the top to [target]; completes when it gets there, or when a
  /// drag or another motion takes over (a cancelled motion is not an
  /// error: the sheet is simply somewhere else now).
  ///
  /// A spring toward a [target] past [hiddenAt] (the top at which the sheet
  /// is out of sight) ends as it passes it: what it has left to travel
  /// cannot be seen. A timed motion runs its whole duration, as the
  /// platform's does.
  Future<void> _moveTo(
    double target,
    AttachSheetMotion motion, {
    double velocity = 0,
    double? hiddenAt,
  }) async {
    _barStill = false;
    if (_speed.isInstant) {
      _$top.value = target;
      return;
    }
    final ticker = switch (motion) {
      AttachSheetMotion$Spring(:final spring) => _$top.animateWith(
        _SpringUntilHidden(
          SpringSimulation(
            spring,
            _$top.value,
            target,
            velocity,
            tolerance: _springTolerance(1),
          ),
          hiddenAt: switch (hiddenAt) {
            final hidden? when target > hidden => hidden,
            _ => double.infinity,
          },
        ),
      ),
      AttachSheetMotion$Timed(:final spec) => _timed(target, spec),
    };
    try {
      await ticker.orCancel;
    } on TickerCanceled {
      return;
    }
    // A spring stops within its tolerance of the target; land on it.
    if (mounted) _$top.value = target;
  }

  /// When a spring of the sheet is at rest on the screen: within a
  /// physical pixel of its end and moving less than one a frame at 60 Hz,
  /// for a channel whose unit spans [unit] logical pixels (one for the top,
  /// in pixels; [_morphTolerances] for the morph's channels).
  ///
  /// The default tolerance (a thousandth of a unit, and of a unit per
  /// second) does not know what a unit is on the screen: on the top, in
  /// pixels, a close spring crept its last invisible fractions of a pixel
  /// for one to two seconds after the sheet had gone from sight, and its
  /// route, barrier and all, took every touch until it stopped.
  Tolerance _springTolerance(double unit) {
    // A channel that spans less than a pixel is at rest anywhere.
    final distance =
        1 / (MediaQuery.devicePixelRatioOf(context) * math.max(unit, 1));
    return Tolerance(distance: distance, velocity: distance * 60);
  }

  /// The morph channels' rest, each by the pixels its unit spans between
  /// the attach button and the sheet at its top now: the centres' distance,
  /// the larger change of side, the change of corner radius.
  ({Tolerance position, Tolerance bounds, Tolerance corners})
  _morphTolerances() {
    final anchor = widget.opening.anchor ?? Rect.zero;
    final top = _$top.value;
    final sheet = Rect.fromLTWH(
      0,
      top,
      _size.width,
      math.max(0, _size.height - top),
    );
    final radius = _policy.cornerRadiusFor(_size);
    return (
      position: _springTolerance((sheet.center - anchor.center).distance),
      bounds: _springTolerance(
        math.max(
          (sheet.width - anchor.width).abs(),
          (sheet.height - anchor.height).abs(),
        ),
      ),
      corners: _springTolerance((radius - anchor.shortestSide / 2).abs()),
    );
  }

  TickerFuture _timed(double target, MotionSpec spec) {
    final scaled = spec.withSpeed(_speed);
    return _$top.animateTo(
      target,
      duration: scaled.duration,
      curve: scaled.curve,
    );
  }

  void _open() {
    _opened = true;
    widget.host.opened(widget.opening);
    if (_morph case final morph? when !_speed.isInstant) {
      _$top.value = _collapsedTop;
      unawaited(_morphOut(morph));
    } else {
      _$top.value = _policy.openFrom(_size, _collapsedTop);
      unawaited(_moveTo(_collapsedTop, _policy.openMotion));
    }
    final dimIn = _policy.dimIn.withSpeed(_speed);
    _dimCurve = dimIn.curve;
    void fadeIn() => _$dim.animateTo(1, duration: dimIn.duration);
    final delay = _speed.scale(_policy.dimDelay);
    if (delay == Duration.zero) {
      fadeIn();
    } else {
      _$dimDelay = Timer(delay, fadeIn);
    }
  }

  /// The morph to run: the policy's, when the host gave the attach button's
  /// rect.
  AttachSheetMorph? get _morph =>
      widget.opening.anchor == null ? null : _policy.morph;

  Future<void> _morphOut(AttachSheetMorph morph) async {
    setState(() => _morphing = true);
    _$morphPosition.value = 0;
    _$morphBounds.value = 0;
    _$morphCorners.value = 0;
    _$morphContent.value = 0;
    final corners = morph.openCorners.withSpeed(_speed);
    final content = morph.openContent.withSpeed(_speed);
    unawaited(
      _$morphCorners.animateTo(
        1,
        duration: corners.duration,
        curve: corners.curve,
      ),
    );
    unawaited(
      _$morphContent.animateTo(
        1,
        duration: content.duration,
        curve: content.curve,
      ),
    );
    final tolerance = _morphTolerances();
    await _settle([
      _$morphPosition.animateWith(
        SpringSimulation(
          morph.openPosition,
          0,
          1,
          morph.openPositionVelocity,
          tolerance: tolerance.position,
        ),
      ),
      _$morphBounds.animateWith(
        SpringSimulation(
          morph.openBounds,
          0,
          1,
          0,
          tolerance: tolerance.bounds,
        ),
      ),
    ]);
    if (!mounted || _closing) return;
    _$morphPosition.value = 1;
    _$morphBounds.value = 1;
    _$morphCorners.value = 1;
    setState(() => _morphing = false);
  }

  /// Shrinks the sheet back into the attach button from wherever its
  /// channels are, keeping their velocities, so a close that interrupts the
  /// open reverses it.
  Future<void> _morphBack(AttachSheetMorph morph) async {
    setState(() => _morphing = true);
    final content = morph.closeContent.withSpeed(_speed);
    unawaited(
      _$morphContent.animateTo(
        0,
        duration: content.duration,
        curve: content.curve,
      ),
    );
    final tolerance = _morphTolerances();
    SpringSimulation back(
      AnimationController c,
      SpringDescription spring,
      Tolerance tolerance,
    ) => SpringSimulation(spring, c.value, 0, c.velocity, tolerance: tolerance);
    await _settle([
      _$morphPosition.animateWith(
        back(_$morphPosition, morph.closePosition, tolerance.position),
      ),
      _$morphBounds.animateWith(
        back(_$morphBounds, morph.closeBounds, tolerance.bounds),
      ),
      _$morphCorners.animateWith(
        back(_$morphCorners, morph.closeCorners, tolerance.corners),
      ),
    ]);
  }

  /// Waits for every ticker; a cancelled one counts as settled.
  static Future<void> _settle(List<TickerFuture> tickers) async {
    for (final ticker in tickers) {
      try {
        await ticker.orCancel;
      } on TickerCanceled {
        continue;
      }
    }
  }

  /// [target] as the morph draws it now: between the attach button's rect
  /// and [target] by the position and bounds channels.
  Rect _morphed(Rect target) {
    final anchor = widget.opening.anchor;
    if (!_morphing || anchor == null) return target;
    final center = Offset.lerp(
      anchor.center,
      target.center,
      _$morphPosition.value,
    )!;
    final width = lerpDouble(anchor.width, target.width, _$morphBounds.value)!;
    final height = lerpDouble(
      anchor.height,
      target.height,
      _$morphBounds.value,
    )!;
    return Rect.fromCenter(
      center: center,
      width: math.max(0, width),
      height: math.max(0, height),
    );
  }

  /// [radius] as the morph draws it now: from the button's round end.
  double _morphedRadius(double radius) {
    final anchor = widget.opening.anchor;
    if (!_morphing || anchor == null) return radius;
    return math.max(
      0,
      lerpDouble(anchor.shortestSide / 2, radius, _$morphCorners.value)!,
    );
  }

  double get _contentOpacity =>
      _morphing ? _$morphContent.value.clamp(0.0, 1.0) : 1;

  Listenable get _morphChannels => Listenable.merge([
    _$morphPosition,
    _$morphBounds,
    _$morphCorners,
    _$morphContent,
  ]);

  void _syncHeader() {
    final fade = _policy.headerFade;
    if (fade == null || !_opened || _closing) return;
    // Crossing the policy's line (or reaching the top without one) turns
    // the pinned bar on, and leaving it off, either way at once.
    final within = _policy.pinnedWithin(_size);
    final pinnedNow = within == null
        ? isExpanded
        : _$top.value - _floorTop <= within + 0.5;
    final target = pinnedNow ? 1.0 : 0.0;
    if (_headerTarget == target) return;
    _headerTarget = target;
    final spec = fade.withSpeed(_speed);
    // The spec's time whatever is left of the way: a turned fade eases out
    // as a whole one does.
    _$header.animateTo(target, duration: spec.duration, curve: spec.curve);
  }

  double _headerTarget = 0;

  // --- Drive (the page's scroll hands drags here) ---

  @override
  bool get takesDrags =>
      _opened &&
      !_closing &&
      !_morphing &&
      _card == null &&
      panEnabled &&
      !(_policy.panDisabledWithKeyboard && _keyboardUp);

  @override
  bool get isAtTop => isExpanded;

  @override
  bool get endsDrag => _$discardPending;

  @override
  void dragStarted() {
    _$sheetDragging = true;
    _$sheetMoved = false;
    _$discardPending = false;
    _$startedExpanded = isExpanded;
    _$top.stop();
  }

  @override
  double dragSheet(double delta) {
    _barStill = false;
    if (_$discardPending) return 0;
    _$sheetMoved = true;
    // The page's own pixels are as large as the sheet is drawn; the top
    // moves by the finger's.
    final scale = _floatAt(_$top.value)?.scale ?? 1;
    final next = _$top.value + delta * scale;
    if (delta < 0) {
      final clamped = math.max(next, _expandedTop);
      _$top.value = clamped;
      return (next - clamped) / scale;
    }
    _$top.value = next;
    final threshold = _policy.discardPanThreshold;
    if (threshold != null &&
        widget.selection.isNotEmpty &&
        next - _collapsedTop > threshold) {
      _$discardPending = true;
    }
    return 0;
  }

  @override
  void carryFling(double velocity) {
    AttachLog.log(
      AttachLog.panel,
      'settle: the page fling reached its top at $velocity px/s, the sheet '
      'carries it from ${_$top.value}',
    );
    unawaited(_fling(velocity, (_) {}));
  }

  @override
  bool release(double velocity, void Function(double) handBack) {
    _$sheetDragging = false;
    if (!_$sheetMoved) return false;
    _$sheetMoved = false;
    if (_$discardPending) {
      _$discardPending = false;
      unawaited(_askThenSettle());
      return true;
    }
    final decision = _policy.release(
      AttachSheetReleaseInput(
        top: _$top.value,
        collapsedTop: _collapsedTop,
        expandedTop: _expandedTop,
        velocity: velocity,
        startedExpanded: _$startedExpanded,
        devicePixelRatio: _devicePixelRatio,
      ),
    );
    AttachLog.log(
      AttachLog.panel,
      'settle: released at ${_$top.value} (rest $_collapsedTop, top '
      '$_expandedTop) moving $velocity px/s: '
      '${switch (decision) {
        null => 'the page',
        AttachSheetRelease.fling when velocity == 0 => 'stays (no fling)',
        final AttachSheetRelease decision => decision.name,
      }}',
    );
    switch (decision) {
      case null:
        return false;
      case AttachSheetRelease.dismiss:
        if (widget.selection.isNotEmpty) {
          unawaited(_askThenSettle());
        } else {
          unawaited(close(const AttachOutcome.cancelled(), velocity: velocity));
        }
      case AttachSheetRelease.expand:
        unawaited(
          _moveTo(
            _expandedTop,
            _policy.settleMotion(decision),
            velocity: velocity,
          ),
        );
      case AttachSheetRelease.collapse:
        unawaited(
          _moveTo(
            _collapsedTop,
            _policy.settleMotion(decision),
            velocity: velocity,
          ),
        );
      case AttachSheetRelease.holdExpanded:
        unawaited(_moveTo(_expandedTop, _policy.settleMotion(decision)));
      case AttachSheetRelease.holdCollapsed:
        unawaited(_moveTo(_collapsedTop, _holdMotion()));
      case AttachSheetRelease.fling:
        unawaited(_fling(velocity, handBack));
    }
    return true;
  }

  /// Asks before a pull with a selection closes the sheet, the sheet
  /// staying where the pull left it while the question is up: kept, it
  /// returns to its rest on the keep spring; discarded, it closes from
  /// there.
  Future<void> _askThenSettle() async {
    await requestDismiss();
    if (!mounted || _closing) return;
    await _moveTo(_collapsedTop, switch (_policy.keepSpring) {
      final spring? => AttachSheetMotion.spring(spring),
      null => _holdMotion(),
    });
  }

  AttachSheetMotion _holdMotion() => AttachSheetMotion.timed(
    _policy.holdMotion((_$top.value - _collapsedTop).abs()),
  );

  /// The page's fling carried by the sheet between its rest and its top:
  /// at the top the rest of the velocity scrolls the page; at the rest it
  /// stops. Where it stops, a sheet inside the snap zone goes to the top.
  Future<void> _fling(
    double velocity,
    void Function(double scrollVelocity) handBack,
  ) async {
    if (velocity != 0 && !_speed.isInstant) {
      final fling = _SheetFling(
        start: _$top.value,
        min: _expandedTop,
        max: _collapsedTop,
        fling: ViewportSplineFlingSimulation(velocity: velocity),
      );
      try {
        await _$top.animateWith(fling).orCancel;
      } on TickerCanceled {
        return;
      }
      if (!mounted) return;
      if (fling.hitMin && fling.lastVelocity < 0) {
        handBack(-fling.lastVelocity);
        return;
      }
    }
    await _snap();
  }

  Future<void> _snap() async {
    final zone = _policy.pinSnapZone(_size);
    final above = _$top.value - _expandedTop;
    // From the edge as the content puts it (a page header's growth over
    // the top counted), to the edge's highest.
    final grown = math.max(0, _$extension.value?.value ?? 0);
    final edge = _$top.value - grown - _floorTop;
    if (zone != null && above > 0.5 && edge < zone) {
      await _moveTo(
        _expandedTop,
        _policy.dockMotion(above, _size.height - _expandedTop),
      );
    }
  }

  /// The top drawn: off the bottom edge until the open starts.
  double get _shownTop => _opened ? _$top.value : _size.height;

  // --- Taps ---

  void _tapScrim() {
    if (!_policy.dismissesOnTapAbove || !dismissesOnTapAbove) return;
    unawaited(requestDismiss());
  }

  // --- Build ---

  void _measure(BoxConstraints constraints) {
    final media = MediaQuery.of(context);
    _size = constraints.biggest;
    final padding = media.padding;
    final keyboard = _keyboard = _sheetKeyboard(media.viewInsets.bottom);
    _statusBar = padding.top;
    _devicePixelRatio = media.devicePixelRatio;
    _speed = ChromeMotionScope.of(context).speed;
    final anchor =
        widget.opening.anchor ??
        Rect.fromLTWH(_size.width / 2, _size.height, 0, 0);
    _card = _policy.cardFor(_size, padding, anchor: anchor);
    _float = _policy.floatFor(_size, padding);
    final card = _card;
    if (card != null) {
      _collapsedTop = card.top;
      _expandedTop = card.top;
      _floorTop = card.top;
    } else {
      // With the keyboard up the rest is taken over the window above it.
      final over = _policy.restRisesWithKeyboard && keyboard > 0
          ? Size(_size.width, _size.height - keyboard)
          : _size;
      _collapsedTop = _$restTop ?? _policy.collapsedTop(over, padding);
      _floorTop = math.min(_policy.expandedTop(_size, padding), _collapsedTop);
      // Docked below the edge's highest by the bleed: the content starts
      // there, the edge bleeds up over the last of the way.
      _expandedTop = math.min(
        _floorTop + _policy.topBleed(_size),
        _collapsedTop,
      );
      if (_policy.restRisesWithKeyboard) _followRest();
    }
    if (!_opened) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_opened) _open();
      });
    }
  }

  // The rest rose with the keyboard: a sheet below it follows it up frame
  // by frame as the keyboard rises. It only pulls up: as the keyboard goes
  // and the rest returns, the sheet stays where it is. Only while the
  // sheet's keyboard is up: any other relayout (the host's keyboard going
  // as the sheet opens) would cut the open's motion short at the rest.
  void _followRest() {
    if (!_keyboardUp) return;
    if (!_opened || _closing || _morphing || _$sheetDragging) return;
    final top = _$top.value;
    if (top <= _collapsedTop) return;
    final to = _collapsedTop;
    if ((top - to).abs() < 0.5) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _closing || _$sheetDragging) return;
      _$top.stop();
      _$top.value = to;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.attachOf(context);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        // A menu or a peek over the sheet closes itself.
        if (didPop || ChromeBackClaim.isHeldOn(ModalRoute.of(this.context))) {
          return;
        }
        unawaited(requestDismiss());
      },
      child: _AttachSheetScope(
        controller: this,
        child: LayoutBuilder(
          builder: (context, constraints) {
            _measure(constraints);
            final card = _card;
            // The sheet's background and page are the glass source; the
            // bars, outside it, sample it. A glass inside the page samples
            // a scope of its own or filters the scene (never the source it
            // is in).
            Widget sampled(List<Widget> layers) => widget.host.samplesGlass
                ? Positioned.fill(
                    child: GlassSource(child: Stack(children: layers)),
                  )
                : Positioned.fill(child: Stack(children: layers));
            final stack = Stack(
              children: [
                Positioned.fill(child: _scrim(tokens)),
                if (card != null) ...[
                  sampled([_cardLayer(card, tokens)]),
                  if (widget.bottomBar case final bar?)
                    _cardBarLayer(card, bar),
                ] else ...[
                  sampled([_bandLayer(tokens), _sheetLayer(tokens)]),
                  if (widget.bottomBar case final bar?) _barLayer(bar),
                ],
              ],
            );
            return widget.host.samplesGlass
                ? GlassSourceScope(child: stack)
                : stack;
          },
        ),
      ),
    );
  }

  Widget _scrim(AttachTokens tokens) {
    final opacity = _card == null ? _policy.dimOpacity : _policy.cardDimOpacity;
    return GestureDetector(
      key: const ValueKey('attach-sheet-scrim'),
      behavior: HitTestBehavior.opaque,
      onTap: _tapScrim,
      child: AnimatedBuilder(
        animation: _$dim,
        builder: (context, _) {
          final t = _dimCurve.transform(_$dim.value.clamp(0, 1));
          final alpha = (opacity * t).clamp(0.0, 1.0);
          return ColoredBox(color: tokens.scrim.withValues(alpha: alpha));
        },
      ),
    );
  }

  Widget _sheetLayer(AttachTokens tokens) {
    final grabber = _policy.grabber;
    final header = widget.header;
    final content = PrimaryScrollController(
      controller: _$scroll,
      child: Builder(builder: (context) => widget.builder(context, _$scroll)),
    );
    return ValueListenableBuilder<ValueListenable<double>?>(
      valueListenable: _$cover,
      builder: (context, cover, _) =>
          ValueListenableBuilder<ValueListenable<double>?>(
            valueListenable: _$extension,
            builder: (context, extension, _) => _sheetLayerOver(
              tokens,
              content,
              cover ?? _uncovered,
              extension ?? _uncovered,
              grabber: grabber,
              header: header,
            ),
          ),
    );
  }

  Widget _sheetLayerOver(
    AttachTokens tokens,
    Widget content,
    ValueListenable<double> cover,
    ValueListenable<double> extension, {
    required AttachSheetGrabber? grabber,
    required Widget? header,
  }) => AnimatedBuilder(
    animation: Listenable.merge([
      _$top,
      _$header,
      _morphChannels,
      cover,
      extension,
    ]),
    child: content,
    builder: (context, content) {
      final pinned = _$header.value;
      final (:contentTop, :top) = _edge(extension.value, pinned);
      final inset = contentTop - top;
      // At rest the sheet may stand off the screen's edges.
      final float = _floatAt(top);
      final edge = top + (float?.topOffset ?? 0);
      final target = Rect.fromLTWH(
        0,
        edge,
        _size.width,
        math.max(0, _size.height - edge),
      );
      final rect = _morphed(target);
      // The content is laid out once at the sheet's full height and the
      // sheet's top only moves it, as a list whose top padding is the
      // sheet's: its viewport (and a scrollbar's track over it) holds
      // still while the sheet moves; below the screen's edge it is
      // clipped.
      // Grown by a header's upward growth, so its bottom stays on the
      // screen's bottom as the content moves up with the header.
      final contentHeight = math.max<double>(
        0,
        _size.height - _expandedTop + (_shownTop - contentTop),
      );
      final corner = _cornerAt(pinned);
      // The band above is one shape with the sheet: the round corners are
      // the band's top's, not the sheet's own under it.
      final lift = top - _bandAt(top, pinned);
      // Growing out of the button the sheet is round at every corner;
      // at rest only its top corners are.
      final radii = _morphing
          ? BorderRadius.circular(corner)
          : BorderRadius.vertical(
              top: Radius.circular(corner),
              bottom: Radius.circular(float?.bottomRadius ?? 0),
            );
      return Positioned.fromRect(
        key: const ValueKey('attach-sheet'),
        rect: rect,
        child: Transform.scale(
          scale: float?.scale ?? 1,
          child: ClipRRect(
            borderRadius: radii,
            clipper: _GrownClip(radii: radii, above: lift),
            child: ColoredBox(
              color: tokens.background,
              child: Stack(
                children: [
                  // The sheet starts below the status bar: its content
                  // takes no top inset. While it morphs the content keeps
                  // the sheet's size and fades in.
                  Positioned.fill(
                    top: inset,
                    bottom: -inset,
                    child: Opacity(
                      opacity: _contentOpacity,
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minWidth: target.width,
                        maxWidth: target.width,
                        minHeight: contentHeight,
                        maxHeight: contentHeight,
                        child: _ContentInsets(
                          barExtent: widget.bottomBar == null
                              ? null
                              : _$barExtent,
                          barHoldsKeyboard: widget.bottomBarHoldsKeyboard,
                          child: content!,
                        ),
                      ),
                    ),
                  ),
                  if (grabber != null)
                    Positioned(
                      top: grabber.top,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Center(
                          child: Opacity(
                            opacity:
                                (grabber.fadesWithHeader ? 1 - pinned : 1) *
                                (1 - cover.value).clamp(0.0, 1.0),
                            child: Container(
                              key: const ValueKey('attach-sheet-grabber'),
                              width: grabber.size.width,
                              height: grabber.size.height,
                              decoration: BoxDecoration(
                                color: tokens.grabber,
                                borderRadius: BorderRadius.circular(
                                  grabber.size.height / 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (header != null) _headerLayer(header, tokens),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  /// The page's header over the content's top, on the sheet and the card
  /// alike: always there, floating with no fill of its own, or faded in with
  /// the pinned bar.
  Widget _headerLayer(Widget header, AttachTokens tokens) {
    final pinned = _$header.value;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: _policy.headerFade != null && pinned == 0,
        child: Opacity(
          key: const ValueKey('attach-sheet-header'),
          opacity: _policy.headerFade == null ? 1 : pinned,
          child: _policy.headerFade == null
              ? header
              : ColoredBox(color: tokens.header, child: header),
        ),
      ),
    );
  }

  /// The radius of the top corners with the pinned bar's presence [pinned].
  double _cornerAt(double pinned) {
    final radius = _policy.cornerRadiusFor(_size);
    return _morphedRadius(
      _policy.squaresCornersWhenPinned ? radius * (1 - pinned) : radius,
    );
  }

  /// The top of the background over the status bar band at a sheet top of
  /// [top]: where the edge runs up with the pinned bar (a bleed), the band
  /// fills with it, on its time; elsewhere the sheet stands under the band.
  double _bandAt(double top, double pinned) =>
      !_morphing && _expandedTop > _floorTop ? top - _statusBar * pinned : top;

  /// The content's top and the edge drawn, for a header's growth [grown]
  /// and the pinned bar's presence [pinned].
  ({double contentTop, double top}) _edge(double grown, double pinned) {
    // The content stands above the top by the header's growth (its band
    // grows by as much, so what is under the band holds still). The edge
    // stands at the content's top, and runs up by the bleed with the
    // pinned bar (on its own time, the content following the finger),
    // never above the floor.
    final up = _morphing ? 0.0 : math.max<double>(0, grown);
    final contentTop = _shownTop - up;
    final bleed = _morphing
        ? 0.0
        : math.max<double>(0, _expandedTop - _floorTop - up);
    final top = math.max(
      _morphing ? double.negativeInfinity : _floorTop,
      contentTop - bleed * pinned,
    );
    return (contentTop: contentTop, top: top);
  }

  // How the sheet at [top] stands off the screen's edges; null for a sheet
  // from side to side.
  ({double scale, double topOffset, double bottomRadius})? _floatAt(
    double top,
  ) => _float?.at(
    top: top,
    expandedTop: _expandedTop,
    collapsedTop: _collapsedTop,
    width: _size.width,
  );

  Widget _bandLayer(AttachTokens tokens) =>
      ValueListenableBuilder<ValueListenable<double>?>(
        valueListenable: _$extension,
        builder: (context, extension, _) =>
            _bandLayerOver(tokens, extension ?? _uncovered),
      );

  Widget _bandLayerOver(
    AttachTokens tokens,
    ValueListenable<double> extension,
  ) => AnimatedBuilder(
    animation: Listenable.merge([_$top, _$header, extension, _morphChannels]),
    builder: (context, _) {
      final top = _edge(extension.value, _$header.value).top;
      final band = _bandAt(top, _$header.value);
      final corner = _cornerAt(_$header.value);
      return Positioned(
        key: const ValueKey('attach-sheet-band'),
        left: 0,
        right: 0,
        top: band,
        height: math.max(0, top - band),
        child: IgnorePointer(
          // The sheet's round top is the band's while it is there.
          child: ClipRRect(
            clipper: _GrownClip(
              radii: BorderRadius.vertical(top: Radius.circular(corner)),
              below: corner,
            ),
            child: ColoredBox(color: tokens.background),
          ),
        ),
      );
    },
  );

  Widget _barLayer(Widget bar) => AnimatedBuilder(
    animation: Listenable.merge([_$top, _morphChannels]),
    // The bar is the sheet's surface bar too: a notice over the sheet
    // stands above it.
    child: _MeasureHeight(
      extent: _$barExtent,
      child: ChromeSurfaceBar(child: bar),
    ),
    builder: (context, bar) => Positioned(
      key: const ValueKey('attach-sheet-bar'),
      left: 0,
      right: 0,
      // On the keyboard, as the chat's composer sits on it; a bar that
      // holds the keyboard's place stands on the bottom.
      bottom: widget.bottomBarHoldsKeyboard
          ? 0
          : MediaQuery.viewInsetsOf(context).bottom,
      child: Opacity(
        opacity: _contentOpacity,
        child: Transform.translate(
          offset: Offset(
            0,
            _barStill ? 0 : math.max(0, _shownTop - _collapsedTop),
          ),
          child: bar,
        ),
      ),
    ),
  );

  /// How much of the raised keyboard is in the space under [card], and how
  /// much stands over the card itself.
  ({double under, double over}) _keyboardAt(Rect card) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final under = math.min(
      inset,
      math.max<double>(0, _size.height - card.bottom),
    );
    return (under: under, over: inset - under);
  }

  Widget _cardLayer(Rect card, AttachTokens tokens) {
    final keyboard = _keyboardAt(card);
    return AnimatedBuilder(
      animation: Listenable.merge([_$top, _$header, _morphChannels]),
      child: PrimaryScrollController(
        controller: _$scroll,
        // The card floats clear of the screen's edges: nothing of theirs is
        // the content's to keep off.
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: EdgeInsets.zero,
            viewInsets: EdgeInsets.only(bottom: keyboard.over),
          ),
          child: _ContentInsets(
            barExtent: widget.bottomBar == null ? null : _$barExtent,
            barHoldsKeyboard: widget.bottomBarHoldsKeyboard,
            barHidden: widget.bottomBarHoldsKeyboard ? keyboard.under : 0,
            child: Builder(
              builder: (context) => widget.builder(context, _$scroll),
            ),
          ),
        ),
      ),
      builder: (context, content) => _onCard(
        const ValueKey('attach-sheet-card'),
        card,
        surface: tokens.background,
        child: Stack(
          children: [
            Positioned.fill(child: content!),
            if (widget.header case final header?) _headerLayer(header, tokens),
          ],
        ),
      ),
    );
  }

  /// The bottom bar at the card's bottom edge, over it as it is over the
  /// sheet: outside the glass source, moving and fading with the card.
  ///
  /// A raised keyboard lifts it by what stands over the card. A bar that
  /// holds the keyboard's place holds the whole of it, so it sinks by the part
  /// under the card instead.
  Widget _cardBarLayer(Rect card, Widget bar) {
    final keyboard = _keyboardAt(card);
    final holds = widget.bottomBarHoldsKeyboard;
    final media = MediaQuery.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge([_$top, _morphChannels]),
      child: MediaQuery(
        data: media.copyWith(
          size: card.size,
          padding: EdgeInsets.zero,
          viewInsets: EdgeInsets.only(
            bottom: holds ? media.viewInsets.bottom : keyboard.over,
          ),
        ),
        child: _MeasureHeight(
          extent: _$barExtent,
          child: ChromeSurfaceBar(child: bar),
        ),
      ),
      builder: (context, bar) => _onCard(
        const ValueKey('attach-sheet-card-bar'),
        card,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: holds ? -keyboard.under : keyboard.over,
              child: bar!,
            ),
          ],
        ),
      ),
    );
  }

  /// [child] in [card]'s frame as the card is drawn now, laid out at its full
  /// size; on [surface] with the card's shadow when given.
  ///
  /// The card rises from the bottom edge on the sheet's motion; its contents
  /// fade with the distance left.
  Widget _onCard(Key key, Rect card, {required Widget child, Color? surface}) {
    final travel = (_size.height - card.top).clamp(1, double.infinity);
    final risen = (1 - (_shownTop - card.top) / travel).clamp(0.0, 1.0);
    final radius = BorderRadius.circular(_morphedRadius(_policy.cornerRadius));
    final body = Opacity(
      opacity: _contentOpacity,
      child: OverflowBox(
        minWidth: card.width,
        maxWidth: card.width,
        minHeight: card.height,
        maxHeight: card.height,
        child: child,
      ),
    );
    return Positioned.fromRect(
      key: key,
      rect: _morphed(card.shift(Offset(0, _shownTop - card.top))),
      child: Opacity(
        opacity: _morphing ? 1 : risen,
        child: switch (surface) {
          // Nothing drawn, and nothing in the way of a tap on what is under.
          null => ClipRRect(borderRadius: radius, child: body),
          final surface => DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: const [
                BoxShadow(color: Color(0x4D000000), blurRadius: 80),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: ColoredBox(color: surface, child: body),
            ),
          ),
        },
      ),
    );
  }
}

/// The sheet's content below the status bar: no top padding, and, under a
/// bottom bar, the bar's height as the bottom padding (it includes the safe
/// area), so a page's scrollable keeps its last row clear of the floating
/// bar as the bar grows and shrinks.
class _ContentInsets extends StatelessWidget {
  const _ContentInsets({
    required this.barExtent,
    required this.barHoldsKeyboard,
    required this.child,
    this.barHidden = 0,
  });

  final ValueListenable<double>? barExtent;
  final bool barHoldsKeyboard;

  // How much of the bar is out of the content, below its bottom edge.
  final double barHidden;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bar = barExtent;
    if (bar == null) {
      return MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: child,
      );
    }
    return ValueListenableBuilder<double>(
      valueListenable: bar,
      child: child,
      builder: (context, extent, child) {
        final media = MediaQuery.of(context);
        // The bar stands on the keyboard: the page keeps clear of both.
        return MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(
              top: 0,
              bottom: barHoldsKeyboard
                  ? math.max(0, extent - barHidden)
                  : extent + media.viewInsets.bottom,
            ),
          ),
          child: child!,
        );
      },
    );
  }
}

/// Reports its child's height to [extent] after each layout that changes
/// it.
class _MeasureHeight extends SingleChildRenderObjectWidget {
  const _MeasureHeight({required this.extent, super.child});

  final ValueNotifier<double> extent;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureHeight(extent);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureHeight renderObject,
  ) => renderObject.extent = extent;
}

class _RenderMeasureHeight extends RenderProxyBox {
  _RenderMeasureHeight(this.extent);

  ValueNotifier<double> extent;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == extent.value) return;
    // Told after the frame: listeners rebuild, which a layout may not.
    final target = extent;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Gone with the sheet meanwhile: its notifier went too.
      if (attached) target.value = height;
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}

/// The page's fling, the platform list's spline deceleration, carried by
/// the sheet's top from [start] and stopped at [min] (the top) or [max] (the
/// rest).
class _SheetFling extends Simulation {
  _SheetFling({
    required this.start,
    required this.min,
    required this.max,
    required this.fling,
  });

  final double start;
  final double min;
  final double max;
  final ViewportSplineFlingSimulation fling;

  bool hitMin = false;
  bool _hitMax = false;
  double lastVelocity = 0;

  // An end is reached only moving toward it: a carry that starts at the
  // top (or the rest) and moves away is not done at its first frame.
  @override
  double x(double time) {
    final raw = start + fling.x(time);
    lastVelocity = fling.dx(time);
    if (raw <= min && (raw < min || lastVelocity < 0)) {
      hitMin = true;
      return min;
    }
    if (raw >= max && (raw > max || lastVelocity > 0)) {
      _hitMax = true;
      return max;
    }
    return raw;
  }

  @override
  double dx(double time) => fling.dx(time);

  @override
  bool isDone(double time) => hitMin || _hitMax || fling.isDone(time);
}

/// A spring of the sheet's top that also ends once it reaches [hiddenAt],
/// where the sheet is out of sight.
class _SpringUntilHidden extends Simulation {
  _SpringUntilHidden(this.spring, {required this.hiddenAt})
    : super(tolerance: spring.tolerance);

  final SpringSimulation spring;
  final double hiddenAt;

  @override
  double x(double time) => spring.x(time);

  @override
  double dx(double time) => spring.dx(time);

  @override
  bool isDone(double time) => spring.isDone(time) || spring.x(time) >= hiddenAt;
}

/// Pops the sheet's route with [outcome], and whatever a page pushed over it
/// (a viewer, a menu) first.
void _closeRoute(BuildContext context, AttachOutcome outcome) {
  final route = ModalRoute.of(context);
  final navigator = Navigator.of(context);
  if (route != null && !route.isCurrent) {
    navigator.popUntil((r) => identical(r, route));
  }
  navigator.pop(outcome);
}

/// The chrome bottom sheet opened by its content: the attach sheet runs its
/// own open and close (the springs to its rest and top, the morph out of
/// the attach button, its scrim's delayed dim), so the route shows and goes
/// at once, and the sheet places itself around the keyboard. The route's
/// root gives every page, the panel and the boxes over them the chrome text
/// style. A viewer opened over it zooms it ([ViewerBackdropZoom]).
///
/// The route's pull is off: the attach sheet's own drag moves it (to its
/// rest, its top, or closed by its own rule), so a second owner translating
/// the page under the same finger would move it twice.
ChromeSheetRoute<AttachOutcome> _attachSheetRoute({
  required WidgetBuilder builder,
}) => ChromeSheetRoute<AttachOutcome>(
  builder: (context) => ViewerBackdropZoom(child: builder(context)),
  opening: const ChromeSheetOpening.byContent(),
  draggable: false,
  barrierDismissible: false,
  avoidsKeyboard: false,
  settings: const RouteSettings(name: AttachSheet.routeName),
);

final class _Zero implements ValueListenable<double> {
  const _Zero();

  @override
  double get value => 0;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

/// Clips to a round rect that reaches [above] the box and [below] it: the
/// shape a box shares with what is drawn next to it.
class _GrownClip extends CustomClipper<RRect> {
  const _GrownClip({required this.radii, this.above = 0, this.below = 0});

  final BorderRadius radii;
  final double above;
  final double below;

  @override
  RRect getClip(Size size) =>
      radii.toRRect(Rect.fromLTRB(0, -above, size.width, size.height + below));

  @override
  bool shouldReclip(_GrownClip oldClipper) =>
      oldClipper.radii != radii ||
      oldClipper.above != above ||
      oldClipper.below != below;
}
