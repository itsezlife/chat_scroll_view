import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/src/glass/glass_material.dart';
import 'package:chrome_foundation/src/glass/glass_surface.dart';
import 'package:chrome_foundation/src/menu/glass_menu_entry.dart';
import 'package:chrome_foundation/src/menu/glass_menu_style.dart';
import 'package:chrome_foundation/src/menu/overlay_back_button_listener.dart';
import 'package:chrome_foundation/src/motion/chrome_ink.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/motion/glass_menu_motion.dart';
import 'package:chrome_foundation/src/sheet/chrome_sheet_route.dart'
    show ChromeTextRoot;
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:chrome_foundation/src/theme/chrome_typography.dart';
import 'package:chrome_foundation/src/tokens/glass_material_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The anchor of a **glass menu**: the control the menu grows out of and
/// pours back into, as one glass shape.
///
/// [child] is the control as it stands (its glass and its content). While
/// the menu is up the anchor is hidden: the menu's shape starts on the
/// anchor's box, drawing [content] (the control's content without its
/// glass) fading and shrinking inside it, so the control seems to stretch
/// into the menu. A glass anchor ([glass]) settles with a small squash once
/// the menu has poured back; one without glass has the menu's glass appear
/// over it instead.
///
/// The menu opens from [open], which a button inside [child] calls
/// (`GlassMenuAnchor.of(context).open()`), or from a press held on a
/// [GlassMenuTrigger] inside it, which then slides over the rows. A burst
/// of opens opens one menu: an open while the menu is up or still pouring
/// back does nothing.
class GlassMenuAnchor extends StatefulWidget {
  /// An anchor of [child] for a menu of [entries].
  const GlassMenuAnchor({
    required this.entries,
    required this.child,
    this.content,
    this.style = GlassMenuStyle.standard,
    this.placement = GlassMenuPlacement.below,
    this.anchorRadius,
    this.glass = true,
    this.dismissLabel,
    this.onOpenChanged,
    super.key,
  });

  /// The menu's rows, read each time it opens.
  final List<GlassMenuEntry> Function() entries;

  /// The control.
  final Widget child;

  /// The control's content as the menu's shape draws it while it grows out
  /// of the control; none draws the bare glass.
  final Widget? content;

  /// The menu's geometry.
  final GlassMenuStyle style;

  /// Where the menu stands against the anchor.
  final GlassMenuPlacement placement;

  /// The anchor's corner radius; null is half its shorter side (a pill).
  final double? anchorRadius;

  /// Whether the anchor is drawn on glass of its own, which the menu
  /// stretches.
  final bool glass;

  /// What a tap outside the menu is named to assistive technology.
  final String? dismissLabel;

  /// Called with true as the menu opens and with false once it has gone.
  final ValueChanged<bool>? onOpenChanged;

  /// The nearest anchor's state.
  static GlassMenuAnchorState of(BuildContext context) {
    final state = maybeOf(context);
    assert(state != null, 'no GlassMenuAnchor above this context');
    return state!;
  }

  /// The nearest anchor's state, or null outside one (a copy of the
  /// control drawn inside its open menu).
  static GlassMenuAnchorState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<GlassMenuAnchorState>();

  @override
  State<GlassMenuAnchor> createState() => GlassMenuAnchorState();
}

/// The state of a [GlassMenuAnchor]: opens and closes its menu.
class GlassMenuAnchorState extends State<GlassMenuAnchor>
    with TickerProviderStateMixin {
  late final AnimationController _$settle = AnimationController(vsync: this);
  final ValueNotifier<bool> _$isOpen = ValueNotifier<bool>(false);
  _GlassMenuSession? _$route;
  double _settleFrom = 1;

  /// Whether the menu is up, from its open until it has poured back.
  ValueListenable<bool> get isOpen => _$isOpen;

  @override
  void dispose() {
    _$route?.discard();
    _$settle.dispose();
    _$isOpen.dispose();
    super.dispose();
  }

  /// Opens the menu; completes once it has gone. Does nothing while it is
  /// up. [byGesture] when a held press opened it, which plays the
  /// platform's long-press feedback.
  Future<void> open({bool byGesture = false}) async {
    if (_$route != null) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final motion = ChromeMotionScope.of(context);
    if (byGesture) unawaited(_longPressFeedback());
    // A menu closes the keyboard and gives none back (dart-flutter §10.2):
    // nothing keeps a focused field to restore on the menu's pop.
    FocusManager.instance.primaryFocus?.unfocus();
    final route = _GlassMenuSession(
      anchor: anchor,
      anchorRadius:
          widget.anchorRadius ?? math.min(anchor.width, anchor.height) / 2,
      anchorGlass: widget.glass,
      content: widget.content,
      entries: widget.entries(),
      style: widget.style,
      placement: widget.placement,
      dismissLabel: widget.dismissLabel,
      backDispatcher: Router.maybeOf(context)?.backButtonDispatcher,
      anchorShown: () => mounted && (ModalRoute.isCurrentOf(context) ?? true),
      controller: AnimationController(
        vsync: this,
        duration: motion.speed.scale(
          GlassMenuMotion.durationOf(GlassMenuMotion.openSeconds),
        ),
        reverseDuration: motion.speed.scale(
          GlassMenuMotion.durationOf(GlassMenuMotion.closeSeconds),
        ),
      ),
    );
    _$route = route;
    _$settle.stop();
    setState(() => _$isOpen.value = true);
    widget.onOpenChanged?.call(true);
    // The page's back closes the menu first, before the page's own pop
    // scopes see it as theirs: the menu is not a route of its own.
    final page = ModalRoute.of(context);
    final pop = _MenuPopEntry(route);
    page?.registerPopEntry(pop);
    route.show(Overlay.of(context));
    await route.done;
    page?.unregisterPopEntry(pop);
    pop.dispose();
    _$route = null;
    if (!mounted) return;
    setState(() => _$isOpen.value = false);
    widget.onOpenChanged?.call(false);
    if (widget.glass && route.closedFrom > 0) {
      _settleFrom = route.closedFrom;
      _$settle.duration = motion.speed.scale(
        GlassMenuMotion.durationOf(GlassMenuMotion.settleSeconds),
      );
      unawaited(_$settle.forward(from: 0));
    }
  }

  /// Closes the menu, if it is up.
  void close() => _$route?.dismiss();

  // --- The gesture of a held press ------------------------------------------

  /// Marks the row under [global], the finger of the press that opened the
  /// menu.
  void track(Offset global) => _$route?.track(global);

  /// Chooses the row that finger marked as it slid, where it lifted; with
  /// none marked (lifted past the rows, or where it was held) the menu
  /// stays open.
  void release() => _$route?.release();

  /// Unmarks the row: the press was cancelled.
  void untrack() => _$route?.untrack();

  Future<void> _longPressFeedback() => switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.fuchsia => HapticFeedback.vibrate(),
    TargetPlatform.iOS => HapticFeedback.mediumImpact(),
    _ => Future<void>.value(),
  };

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _$settle,
    builder: (context, child) {
      final wobble = _$settle.isAnimating
          ? GlassMenuMotion.settleWobble(
              _$settle.value * GlassMenuMotion.settleSeconds,
              from: _settleFrom,
            )
          : 0.0;
      final settled = wobble == 0
          ? child!
          : Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(1 + wobble / 2, 1 - wobble, 1),
              child: child,
            );
      return Visibility(
        visible: !_$isOpen.value,
        maintainState: true,
        maintainAnimation: true,
        maintainSize: true,
        child: settled,
      );
    },
    child: widget.child,
  );
}

/// The part of a [GlassMenuAnchor]'s control that opens the menu on a held
/// press: after [holdDuration] it opens it, with the platform's long-press
/// feedback, and keeps the gesture, so the finger slides over the rows,
/// marking the one under it, and lifting it on a row chooses that row.
/// Lifting it past the rows leaves the menu open. A move past the touch
/// slop before the hold ends is a drag, not a press: nothing opens.
///
/// The press wins over [child]'s own tap once held, so the lift that ends
/// the gesture is no tap of the button. A tap is the button's own, which
/// opens the menu through `GlassMenuAnchor.of(context).open()`.
class GlassMenuTrigger extends StatelessWidget {
  /// A trigger around [child].
  const GlassMenuTrigger({required this.child, super.key});

  /// How long a press is held to open the menu: the platform's long press
  /// (400 ms on Android).
  static const Duration holdDuration = GlassMenuMotion.hold;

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
              GlassMenuAnchorState? anchor() =>
                  GlassMenuAnchor.maybeOf(context);
              recognizer.onLongPressStart = (_) {
                if (anchor() case final anchor?) {
                  unawaited(anchor.open(byGesture: true));
                }
              };
              recognizer.onLongPressMoveUpdate = (details) {
                anchor()?.track(details.globalPosition);
              };
              recognizer.onLongPressEnd = (_) {
                anchor()?.release();
              };
              recognizer.onLongPressCancel = () => anchor()?.untrack();
            },
          ),
    },
    child: child,
  );
}

/// The menu's claim on its page's back: while the menu is up the page may
/// not pop, and a back closes the menu.
final class _MenuPopEntry extends PopEntry<Object?> {
  _MenuPopEntry(this.session);

  final _GlassMenuSession session;
  final ValueNotifier<bool> _$canPop = ValueNotifier<bool>(false);

  @override
  ValueListenable<bool> get canPopNotifier => _$canPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (!didPop) session.dismiss();
  }

  void dispose() => _$canPop.dispose();
}

// --- The session -------------------------------------------------------------

// One open of the menu, in an overlay entry over the page rather than a
// route: a pushed route makes the navigator cancel every pointer down in it,
// which would end the held press that opened the menu before it could slide
// over the rows.
final class _GlassMenuSession {
  _GlassMenuSession({
    required this.anchor,
    required this.anchorRadius,
    required this.anchorGlass,
    required this.content,
    required this.entries,
    required this.style,
    required this.placement,
    required this.dismissLabel,
    required this.backDispatcher,
    required this.controller,
    required this.anchorShown,
  });

  final Rect anchor;
  final double anchorRadius;
  final bool anchorGlass;
  final Widget? content;
  final List<GlassMenuEntry> entries;
  final GlassMenuStyle style;
  final GlassMenuPlacement placement;
  final String? dismissLabel;
  final BackButtonDispatcher? backDispatcher;

  /// The open (forward) and the close (reverse).
  final AnimationController controller;

  /// Whether the anchor's page is still the top one.
  final bool Function() anchorShown;

  final Completer<void> _done = Completer<void>();
  final GlobalKey<_GlassMenuViewState> _view = GlobalKey();
  OverlayEntry? _entry;

  /// The shape's progress when the close began, for the anchor's settle.
  double closedFrom = 0;

  // One action per open: a second tap, a lift after a tap, or a tap during
  // the close does nothing.
  bool _chosen = false;

  /// Completes once the menu has poured back and gone.
  Future<void> get done => _done.future;

  /// Whether the menu is closing: it takes no more input, and a press goes
  /// to what is under it.
  bool get isClosing => controller.status == AnimationStatus.reverse;

  void show(OverlayState overlay) {
    final entry = _entry = OverlayEntry(
      builder: (context) => ChromeTextRoot(
        child: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
          },
          child: Actions(
            actions: {
              DismissIntent: CallbackAction<DismissIntent>(
                onInvoke: (_) {
                  dismiss();
                  return null;
                },
              ),
            },
            child: Focus(
              autofocus: true,
              child: OverlayBackButtonListener(
                parentDispatcher: backDispatcher,
                onBackButtonPressed: () async {
                  if (isClosing) return false;
                  dismiss();
                  return true;
                },
                child: _GlassMenuView(key: _view, session: this),
              ),
            ),
          ),
        ),
      ),
    );
    controller.addStatusListener(_onStatus);
    overlay.insert(entry);
    unawaited(controller.forward());
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) discard();
  }

  /// Closes the menu: it pours back into the anchor and goes.
  void dismiss() {
    if (_done.isCompleted || isClosing) return;
    _view.currentState?.closing();
    unawaited(controller.reverse());
  }

  /// Takes the menu away at once.
  void discard() {
    if (_done.isCompleted) return;
    controller.removeStatusListener(_onStatus);
    _entry?.remove();
    _entry = null;
    controller.dispose();
    _done.complete();
  }

  void choose(GlassMenuAction action) {
    if (_chosen || !action.enabled || isClosing || _done.isCompleted) return;
    _chosen = true;
    dismiss();
    action.onSelected();
    // A row that opened a page takes the menu with it: the page covers the
    // anchor, and a menu pouring back over it would draw on top.
    if (!anchorShown()) discard();
  }

  void track(Offset global) => _view.currentState?.track(global);

  // The row the finger marked as it slid, not the one under the lift: a
  // press lifted where it was held, without a slide, chooses nothing, even
  // over a row (the menu covers its anchor).
  void release() {
    final action = _view.currentState?.markedAction;
    _view.currentState?.untrack();
    if (action != null) choose(action);
  }

  void untrack() => _view.currentState?.untrack();
}

// --- The view -----------------------------------------------------------------

class _GlassMenuView extends StatefulWidget {
  const _GlassMenuView({required this.session, super.key});

  final _GlassMenuSession session;

  @override
  State<_GlassMenuView> createState() => _GlassMenuViewState();
}

class _GlassMenuViewState extends State<_GlassMenuView> {
  final ValueNotifier<int?> _$marked = ValueNotifier<int?>(null);
  late final List<GlobalKey> _$rowKeys = [
    for (final _ in _route.entries) GlobalKey(),
  ];

  // Where the clock and the shape stood when the close began.
  double _reverseFrom = 1;
  double _shapeFrom = 1;
  ({double width, double height}) _factors = (width: 0, height: 0);

  /// How soon after the open a tap inside the anchor's box closes the menu:
  /// the second tap of a double tap on the control.
  static const Duration doubleTapWindow = GlassMenuMotion.doubleTapWindow;

  _GlassMenuSession get _route => widget.session;

  AnimationController get _clock => widget.session.controller;

  @override
  void dispose() {
    _$marked.dispose();
    super.dispose();
  }

  /// The close is about to start: the shape pours back from where it is.
  void closing() {
    _reverseFrom = math.max(_clock.value, 1e-6);
    _shapeFrom = math.max(_factors.width, _factors.height).clamp(0.0, 1.0);
    _route.closedFrom = _shapeFrom;
    _$marked.value = null;
  }

  bool get _closing => _route.isClosing;

  ({double width, double height}) _factorsNow() {
    final value = _clock.value;
    if (_closing) {
      final t = (1 - value / _reverseFrom) * GlassMenuMotion.closeSeconds;
      return GlassMenuMotion.closeAt(t, from: _shapeFrom);
    }
    if (_clock.status == AnimationStatus.completed) {
      return (width: 1, height: 1);
    }
    return GlassMenuMotion.openAt(value * GlassMenuMotion.openSeconds);
  }

  GlassMenuAction? actionAt(Offset global) {
    final entries = _route.entries;
    for (var i = 0; i < entries.length; i++) {
      if (entries[i] case final GlassMenuAction action) {
        final box = _$rowKeys[i].currentContext?.findRenderObject();
        if (box is RenderBox && box.hasSize && box.attached) {
          final local = box.globalToLocal(global);
          if ((Offset.zero & box.size).contains(local)) return action;
        }
      }
    }
    return null;
  }

  void track(Offset global) {
    final action = actionAt(global);
    _$marked.value = switch (action) {
      final action? when action.enabled => _route.entries.indexOf(action),
      _ => null,
    };
  }

  void untrack() => _$marked.value = null;

  GlassMenuAction? get markedAction => switch (_$marked.value) {
    final index? => _route.entries[index] as GlassMenuAction,
    null => null,
  };

  void _onShapeDown(PointerDownEvent event) {
    final duration = _clock.duration ?? Duration.zero;
    final sinceOpen = duration * _clock.value;
    if (_clock.status == AnimationStatus.forward &&
        sinceOpen < doubleTapWindow &&
        _route.anchor.contains(event.position)) {
      _route._chosen = true;
      _route.dismiss();
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _route.style;
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.viewPaddingOf(context);
    final menuSize = _menuSize(context, screen, padding);
    final end = _endRect(menuSize, screen);
    final rows = _Rows(
      route: _route,
      rowKeys: _$rowKeys,
      marked: _$marked,
      height: end.height,
    );
    return AnimatedBuilder(
      animation: _clock,
      builder: (context, _) {
        final factors = _factors = _factorsNow();
        final m = math.max(factors.width, factors.height).clamp(0.0, 1.0);
        final opening = !_closing;
        final anchor = _route.anchor;
        final shape = Rect.fromLTRB(
          lerpDouble(anchor.left, end.left, factors.width)!,
          lerpDouble(anchor.top, end.top, factors.height)!,
          lerpDouble(anchor.right, end.right, factors.width)!,
          lerpDouble(anchor.bottom, end.bottom, factors.height)!,
        );
        final radius = GlassMenuMotion.radiusOf(
          shape.size,
          factors.height,
          _route.anchorRadius,
        );
        final glass = ChromeThemeScope.glassOf(context);
        final colorsT = _route.anchorGlass ? m : 1.0;
        final material = GlassMaterial.lerp(
          style.anchorMaterial,
          style.material,
          colorsT,
        );
        final colors = GlassMaterialColors.lerp(
          glass.colorsOf(style.anchorMaterial),
          glass.colorsOf(style.material),
          colorsT,
        );
        final below = _route.placement == GlassMenuPlacement.below;
        final contentOpacity = below
            ? GlassMenuMotion.contentOpacity(m, opening: opening)
            : GlassMenuMotion.contentOpacityAbove(m, opening: opening);
        final anchorOpacity = GlassMenuMotion.anchorContentOpacity(
          m,
          opening: opening,
        );
        final anchorScale = GlassMenuMotion.anchorContentScale(m);
        final contentScale = below
            ? math.max(
                GlassMenuMotion.minContentScale,
                shape.width / math.max(1, end.width),
              )
            : 1.0;
        // Closing, the menu takes nothing: a press goes to what is under it.
        return IgnorePointer(
          ignoring: !opening,
          child: Stack(
            children: [
              // The light dim of the screen, which a press closes the menu on.
              Positioned.fill(
                child: Semantics(
                  label: _route.dismissLabel,
                  onTap: _route.dismiss,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (_) => _route.dismiss(),
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: Color.fromRGBO(
                          0,
                          0,
                          0,
                          GlassMenuMotion.dimOpacity * m,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: shape,
                child: Listener(
                  onPointerDown: _onShapeDown,
                  child: GlassSurface(
                    material: material,
                    colors: colors,
                    cornerRadius: radius,
                    opacity: _route.anchorGlass
                        ? 1
                        : GlassMenuMotion.glassOpacityWithoutAnchorGlass(m),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          if (_route.content case final content?
                              when anchorOpacity > 0.004)
                            Positioned(
                              left: anchor.left - shape.left,
                              top: anchor.top - shape.top,
                              width: anchor.width,
                              height: anchor.height,
                              child: IgnorePointer(
                                child: Opacity(
                                  opacity: anchorOpacity,
                                  child: Transform.scale(
                                    scale: anchorScale,
                                    child: content,
                                  ),
                                ),
                              ),
                            ),
                          if (contentOpacity > 0.004)
                            Positioned.fill(
                              child: OverflowBox(
                                alignment: below
                                    ? AlignmentDirectional.topEnd.resolve(
                                        Directionality.of(context),
                                      )
                                    : Alignment.topCenter,
                                minWidth: end.width,
                                maxWidth: end.width,
                                minHeight: end.height,
                                maxHeight: end.height,
                                child: Transform.scale(
                                  scale: contentScale,
                                  alignment: below
                                      ? AlignmentDirectional.topEnd.resolve(
                                          Directionality.of(context),
                                        )
                                      : Alignment.topCenter,
                                  child: Opacity(
                                    opacity: contentOpacity,
                                    child: rows,
                                  ),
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
          ),
        );
      },
    );
  }

  // The open menu's size: the widest label's row (at least the style's
  // width, at most the screen's less its margins) by the rows' heights
  // (at most what the screen leaves; the rows scroll past it).
  Size _menuSize(BuildContext context, Size screen, EdgeInsets padding) {
    final style = _route.style;
    final textStyle = ChromeTypography.of(
      context,
    ).copyWith(fontSize: style.fontSize);
    final scaler = MediaQuery.textScalerOf(context);
    var width = style.minWidth;
    var height = style.verticalPadding * 2;
    for (final entry in _route.entries) {
      switch (entry) {
        case GlassMenuAction(:final label):
          final painter = TextPainter(
            text: TextSpan(text: label, style: textStyle),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          width = math.max(
            width,
            style.rowInset * 2 + style.labelInset + painter.width,
          );
          painter.dispose();
          height += style.rowHeight;
        case GlassMenuGap():
          height += style.gapHeight;
        case GlassMenuCustom(height: final rowHeight):
          height += rowHeight;
      }
    }
    final maxWidth = screen.width - style.screenMargin * 2;
    final anchor = _route.anchor;
    final maxHeight = switch (_route.placement) {
      GlassMenuPlacement.below =>
        screen.height - _top(screen) - style.screenMargin * 2 - padding.bottom,
      GlassMenuPlacement.above =>
        anchor.bottom - padding.top - style.screenMargin * 2,
    };
    return Size(
      math.min(width.ceilToDouble(), maxWidth),
      math.min(height, math.max(style.rowHeight, maxHeight)),
    );
  }

  double _top(Size screen) {
    final anchor = _route.anchor;
    return math.max(math.min(anchor.top, 0), anchor.top - _route.style.rise);
  }

  Rect _endRect(Size size, Size screen) {
    final style = _route.style;
    final anchor = _route.anchor;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    switch (_route.placement) {
      case GlassMenuPlacement.below:
        final top = _top(screen);
        if (rtl) {
          final left = anchor.left;
          final right = math.min(
            screen.width - style.screenMargin,
            left + size.width,
          );
          return Rect.fromLTWH(
            right - size.width,
            top,
            size.width,
            size.height,
          );
        }
        final right = anchor.right;
        final left = math.max(style.screenMargin, right - size.width);
        return Rect.fromLTWH(left, top, size.width, size.height);
      case GlassMenuPlacement.above:
        final maxLeft = math.max(
          style.screenMargin,
          screen.width - style.screenMargin - size.width,
        );
        final left = math.min(
          maxLeft,
          math.max(style.screenMargin, anchor.center.dx - size.width / 2),
        );
        return Rect.fromLTWH(
          left,
          anchor.bottom - size.height,
          size.width,
          size.height,
        );
    }
  }
}

class _Rows extends StatelessWidget {
  const _Rows({
    required this.route,
    required this.rowKeys,
    required this.marked,
    required this.height,
  });

  final _GlassMenuSession route;
  final List<GlobalKey> rowKeys;
  final ValueListenable<int?> marked;
  final double height;

  @override
  Widget build(BuildContext context) {
    final style = route.style;
    final entries = route.entries;
    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(vertical: style.verticalPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < entries.length; i++)
              switch (entries[i]) {
                final GlassMenuAction action => KeyedSubtree(
                  key: rowKeys[i],
                  child: GlassMenuRow(
                    key: GlassMenuRow.keyOf(action.id),
                    action: action,
                    style: style,
                    marked: marked,
                    index: i,
                    onTap: () => route.choose(action),
                  ),
                ),
                GlassMenuGap() => _Gap(height: style.gapHeight),
                GlassMenuCustom(:final builder, height: final rowHeight) =>
                  SizedBox(
                    key: rowKeys[i],
                    height: rowHeight,
                    child: Builder(builder: builder),
                  ),
              },
          ],
        ),
      ),
    );
  }
}

/// One action row of a **glass menu**: [GlassMenuStyle.rowHeight] tall, its
/// icon at [GlassMenuStyle.rowInset] from the start, its label
/// [GlassMenuStyle.labelInset] after the icon's start in the regular face
/// at [GlassMenuStyle.fontSize], one line. Label and icon are in the
/// palette's text colour, or its destructive colour for a destructive row;
/// a disabled row is drawn at [GlassMenuStyle.disabledOpacity]. The row
/// under a finger sliding over the menu is marked with the press colour.
class GlassMenuRow extends StatelessWidget {
  /// The row of [action].
  const GlassMenuRow({
    required this.action,
    required this.style,
    required this.onTap,
    this.marked,
    this.index = -1,
    super.key,
  });

  /// The key of the row of the action [id] in an open menu, for a test or
  /// a host to find it.
  static ValueKey<String> keyOf(String id) =>
      ValueKey<String>('glass-menu-row-$id');

  /// The row's action.
  final GlassMenuAction action;

  /// The menu's geometry.
  final GlassMenuStyle style;

  /// Chooses the row.
  final VoidCallback onTap;

  /// The index of the row a sliding finger marks, if any.
  final ValueListenable<int?>? marked;

  /// This row's index among the menu's entries.
  final int index;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final color = action.destructive ? palette.destructive : palette.onSurface;
    final press = palette.onSurface.withAlpha(0x0F);
    final row = SizedBox(
      height: style.rowHeight,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: style.rowInset),
        child: Row(
          children: [
            SizedBox(
              width: style.labelInset,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: IconTheme.merge(
                  data: IconThemeData(size: style.iconSize, color: color),
                  child: action.icon ?? const SizedBox.shrink(),
                ),
              ),
            ),
            Flexible(
              child: Text(
                action.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: ChromeTypography.of(
                  context,
                ).copyWith(fontSize: style.fontSize, color: color),
              ),
            ),
          ],
        ),
      ),
    );
    final listenable = marked;
    return Semantics(
      button: true,
      enabled: action.enabled,
      label: action.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: action.enabled ? 1 : style.disabledOpacity,
        child: ChromeInk(
          color: press,
          onTap: action.enabled ? onTap : null,
          child: switch (listenable) {
            null => row,
            final listenable => ValueListenableBuilder<int?>(
              valueListenable: listenable,
              builder: (context, marked, child) => ColoredBox(
                color: marked == index ? press : const Color(0x00000000),
                child: child,
              ),
              child: row,
            ),
          },
        ),
      ),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: ColoredBox(
      color: ChromeThemeScope.paletteOf(
        context,
      ).onSurface.withValues(alpha: 0.06),
    ),
  );
}
