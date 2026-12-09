import 'dart:async';
import 'dart:math' as math;

import 'package:chrome_foundation/src/menu/chrome_menu_body.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_entry.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_style.dart';
import 'package:chrome_foundation/src/menu/classic_menu_look.dart';
import 'package:chrome_foundation/src/motion/peek_timing.dart';
import 'package:chrome_foundation/src/peek/peek_keeps_tap.dart';
import 'package:chrome_foundation/src/peek/peek_session.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Where a card peek's parts stand in the window: pure, so a host and a
/// test read the same numbers.
///
/// The card spans the window less [sideMargin] each side. With a menu, the
/// card starts at the top inset and ends [menuGap] above the menu, whose
/// card stands at the start edge [menuBottomInset] above the bottom inset.
/// With none (a passive peek), it is inset [passiveMargin] from both
/// insets and [arrow] says where the pull arrow sits, [arrowGap] above it.
/// A preferred height (a short screen) centres a shorter card between the
/// top inset and the bottom.
@immutable
final class PeekCardLayout {
  const PeekCardLayout._({required this.card, this.menu, this.arrow});

  /// Places the card in a [window] with [padding] (the safe insets), with a
  /// menu card of [menu] size or none, at [preferredHeight] when the screen
  /// asks for a shorter card, in [direction].
  factory PeekCardLayout.place({
    required Size window,
    required EdgeInsets padding,
    Size? menu,
    double? preferredHeight,
    TextDirection direction = TextDirection.ltr,
  }) {
    const left = sideMargin;
    final right = window.width - sideMargin;
    Rect? menuRect;
    double top;
    double bottom;
    if (menu != null) {
      final menuBottom = window.height - padding.bottom - menuBottomInset;
      final menuLeft = direction == TextDirection.ltr
          ? sideMargin
          : window.width - sideMargin - menu.width;
      menuRect = Rect.fromLTWH(
        menuLeft,
        menuBottom - menu.height,
        menu.width,
        menu.height,
      );
      top = padding.top;
      bottom = menuRect.top - menuGap;
    } else {
      top = padding.top + passiveMargin;
      bottom = window.height - padding.bottom - passiveMargin;
    }
    if (preferredHeight case final height?
        when height > 0 && height < bottom - padding.top) {
      top = padding.top + (bottom - padding.top - height) / 2;
      bottom = top + height;
    }
    final card = Rect.fromLTRB(left, top, right, math.max(top, bottom));
    final arrow = menu == null
        ? Rect.fromLTWH(
            card.center.dx - arrowSize.width / 2,
            card.top - arrowGap - arrowSize.height,
            arrowSize.width,
            arrowSize.height,
          )
        : null;
    return PeekCardLayout._(card: card, menu: menuRect, arrow: arrow);
  }

  /// The card's margin each side: 8.
  static const double sideMargin = 8;

  /// The passive card's margin from the top and bottom insets: 24.
  static const double passiveMargin = 24;

  /// From the menu card's top up to the card's bottom: 10.
  static const double menuGap = 10;

  /// From the bottom inset up to the menu card's bottom: 38.
  static const double menuBottomInset = 38;

  /// The pull arrow's size: 32 by 16.
  static const Size arrowSize = Size(32, 16);

  /// From the arrow's bottom up to the card's top: 12.
  static const double arrowGap = 12;

  /// The card.
  final Rect card;

  /// The menu card, or null.
  final Rect? menu;

  /// The pull arrow of a passive card, or null.
  final Rect? arrow;
}

/// The **card peek**: a screen (a chat, a profile) in a rounded card over
/// the scrim, its menu under it at the start edge: the chat preview.
///
/// One progress drives it all: the card and its menu fade in and grow from
/// 0.7 about the window's centre (past 1 on the open's overshoot), and go
/// to 0.9 as they fade out; with a menu the card rises 40 into place and
/// the menu drops 70 into place growing from 0.95 as they come in (they
/// stay in place as they go). A passive card (no menu) follows the pull up
/// and shows an arrow over it. Expanding, the card fills the window and
/// bounces 1 → 1.05 → 1.
///
/// The content of a card with a menu takes no tap and no long press: its
/// scrolls alone reach it. A tap on it (a press that moved less than
/// [tapSlop] and was held no longer than `PeekTiming.tapTimeout`) is a tap
/// on the content for the policy (it expands a chat preview); a press held
/// still for `PeekTiming.cardContentHold` is the card's, so no long press
/// in the content fires (a scroll that starts later is the card's too). A
/// press on a control the content wraps in a [PeekKeepsTap] (a chat's
/// page-down button) is the control's alone: it never expands. A press on
/// a part wrapped in a [PeekExpandsOnLift] (a chat's header) expands as it
/// lifts, however it moved. A passive card's content takes nothing.
final class PeekCardFrame<S extends Object> extends PeekFrame<S> {
  /// A card of [content], with [menu]'s rows under it when it gives any.
  const PeekCardFrame({
    required this.content,
    this.menu,
    this.preferredHeight,
    this.motion = PeekMotion.card,
    this.menuLook = defaultMenuLook,
    this.screenCorners = true,
  });

  /// The menu's look: the classic popup's card, rows 48 tall and at least
  /// 160 wide, corners 12.
  static const ClassicMenuLook defaultMenuLook = ClassicMenuLook(
    style: ChromeMenuStyle(minWidth: 160),
    shadows: menuShadow,
  );

  /// The menu card's shadow: the popup's nine-patch, a hairline at 13 %
  /// black on the card's edge over a faint shadow 3 deep at the top and
  /// sides and 5 at the bottom; the same black in both themes.
  static const List<BoxShadow> menuShadow = [
    BoxShadow(color: Color(0x21000000), spreadRadius: 1 / 3),
    BoxShadow(color: Color(0x1F000000), blurRadius: 3, offset: Offset(0, 1)),
  ];

  /// The press on the content that is still a tap: 6.
  static const double tapSlop = 6;

  /// The top corners of a card that shows a chat: 29.
  static const double chatTopRadius = 29;

  /// The bottom corners of a chat card with a menu: 12.
  static const double chatBottomRadius = 12;

  /// The corners of another screen's card: 24 with no menu, 12 with one.
  static const double screenRadius = 24;

  /// The card's shadow: Material elevation 4 in `0xB0000000`.
  static const List<BoxShadow> shadow = [
    BoxShadow(color: Color(0x21000000), offset: Offset(0, 2), blurRadius: 4),
    BoxShadow(color: Color(0x11000000), offset: Offset(0, 4), blurRadius: 8),
  ];

  /// The content of the card for a source.
  final Widget Function(BuildContext context, S source) content;

  /// The menu rows for a source; none or empty for a passive card.
  final List<ChromeMenuEntry> Function(S source)? menu;

  /// The card's height a source asks for (a short screen), or null.
  final double? Function(S source)? preferredHeight;

  @override
  final PeekMotion motion;

  /// How the menu looks.
  final ClassicMenuLook menuLook;

  /// Whether the card has a chat's corners (29 at the top; 12 at the bottom
  /// with a menu, 29 without), not another screen's (24, or 12 with a
  /// menu).
  final bool screenCorners;

  @override
  bool hasMenu(S source) => menu?.call(source).isNotEmpty ?? false;

  /// The card's corners, with a menu or not.
  BorderRadius radiusOf({required bool withMenu}) => screenCorners
      ? BorderRadius.vertical(
          top: const Radius.circular(chatTopRadius),
          bottom: Radius.circular(withMenu ? chatBottomRadius : chatTopRadius),
        )
      : BorderRadius.circular(withMenu ? 12 : screenRadius);

  @override
  Widget build(BuildContext context, PeekView<S> view) =>
      _PeekCardView<S>(frame: this, view: view);
}

class _PeekCardView<S extends Object> extends StatefulWidget {
  const _PeekCardView({required this.frame, required this.view});

  final PeekCardFrame<S> frame;
  final PeekView<S> view;

  @override
  State<_PeekCardView<S>> createState() => _PeekCardViewState<S>();
}

class _PeekCardViewState<S extends Object> extends State<_PeekCardView<S>> {
  ChromeMenuBodyController? _$menu;
  final PeekTapClaims _$claims = PeekTapClaims();
  final Map<int, _ContentPress> _$presses = <int, _ContentPress>{};

  PeekView<S> get _view => widget.view;

  @override
  void initState() {
    super.initState();
    // The menu stands with the card from its open:
    // the card is laid out around it, and the lift only lets it take taps.
    final entries = widget.frame.menu?.call(_view.source) ?? const [];
    if (entries.isEmpty) return;
    _$menu = ChromeMenuBodyController(
      entries: entries,
      style: widget.frame.menuLook.style,
      onClose: _view.session.close,
      onChoose: _view.choose,
    );
    _view.backHandler = _$menu!.back;
  }

  @override
  void dispose() {
    _view.backHandler = null;
    for (final press in _$presses.values) {
      press.end();
    }
    _$presses.clear();
    _$menu?.dispose();
    super.dispose();
  }

  // A press on the content joins the gesture arena as the card: it takes a
  // tap as it lifts and a still press at the hold, so neither reaches the
  // content; a scroll that claims the press first is the content's.
  void _onDown(PointerDownEvent event) {
    final claim = _$claims.claimOf(event.pointer);
    // A control's own press (claimed by a PeekKeepsTap under the card,
    // which hears it first) is the control's.
    if (claim == PeekPressClaim.keep) return;
    _$presses.remove(event.pointer)?.end();
    _$presses[event.pointer] = _ContentPress(
      pointer: event.pointer,
      at: event.position,
      expandsOnLift: claim == PeekPressClaim.expandOnLift,
    );
  }

  void _onMove(PointerMoveEvent event) {
    final press = _$presses[event.pointer];
    if (press == null) return;
    if ((event.position - press.at).distance > PeekCardFrame.tapSlop) {
      press.moved = true;
    }
  }

  void _onUp(PointerUpEvent event) {
    _$claims.release(event.pointer);
    final press = _$presses.remove(event.pointer);
    if (press == null) return;
    final tap =
        press.expandsOnLift ||
        (press.quick &&
            !press.moved &&
            (event.position - press.at).distance <= PeekCardFrame.tapSlop);
    // Taken before the content's recognizers hear the lift: whatever they
    // would make of it (a link, a message), the card has it.
    if (press.take() && tap) _view.tapContent();
  }

  void _onCancel(PointerCancelEvent event) {
    _$claims.release(event.pointer);
    _$presses.remove(event.pointer)?.end();
  }

  @override
  Widget build(BuildContext context) {
    final view = _view;
    final frame = widget.frame;
    final palette = ChromeThemeScope.paletteOf(context);
    final media = MediaQuery.of(context);
    final menu = _$menu;
    final v = view.value;
    final opacity = v.clamp(0.0, 1.0);
    // The card and its menu are one container, scaled about the window's
    // centre: up from 0.7 (past 1 on the overshoot), down to 0.9.
    final scale = view.closing ? 0.9 + 0.1 * v : 0.7 + 0.3 * v;
    // The card's rise and the menu's drop play on the open only: going, they
    // stay in place and only fade and shrink with the container.
    final open = view.closing ? 1.0 : v;
    final rise = menu != null ? 40 * (1 - open) : 0.0;
    final expand = view.expand;
    final expanded = expand != null;
    final bounce = switch (expand) {
      final t? =>
        1 + 0.05 * (1 - (2 * frame.motion.expandValueOf(t) - 1).abs()),
      null => 1.0,
    };
    final radius = expanded
        ? BorderRadius.zero
        : frame.radiusOf(withMenu: menu != null);
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: PeekCardFrame.shadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: palette.surface,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _onDown,
            onPointerMove: _onMove,
            onPointerUp: _onUp,
            onPointerCancel: _onCancel,
            // A passive card takes no press at all: the finger that holds
            // it is still down, and its lift closes it.
            child: AbsorbPointer(
              absorbing: menu == null && !expanded,
              child: PeekKeepsTap.scope(
                claims: _$claims,
                child: frame.content(context, view.source),
              ),
            ),
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) => Transform.scale(
        scale: expanded ? 1 : scale,
        child: Opacity(
          opacity: expanded ? 1 : opacity,
          child: CustomMultiChildLayout(
            delegate: _CardPlacement(
              padding: media.viewPadding,
              preferredHeight: frame.preferredHeight?.call(view.source),
              direction: Directionality.of(context),
              withMenu: menu != null,
              expanded: expanded,
            ),
            children: [
              LayoutId(
                id: _Part.card,
                child: Transform.scale(
                  scale: bounce,
                  child: Transform.translate(
                    offset: Offset(0, expanded ? 0 : rise + view.offset),
                    child: card,
                  ),
                ),
              ),
              if (menu != null && !expanded)
                LayoutId(
                  id: _Part.menu,
                  child: Transform.translate(
                    offset: Offset(0, -70 * (1 - open)),
                    child: Transform.scale(
                      scale: 0.95 + 0.05 * open,
                      // Held, the rows take no taps: the finger is still
                      // down on the press that opened the peek.
                      child: IgnorePointer(
                        ignoring: !view.phase.menuShown,
                        child: ChromeMenuBody(
                          controller: menu,
                          look: frame.menuLook,
                          maxWidth:
                              constraints.maxWidth -
                              2 * PeekCardLayout.sideMargin,
                        ),
                      ),
                    ),
                  ),
                ),
              if (menu == null && !expanded)
                LayoutId(
                  id: _Part.arrow,
                  child: IgnorePointer(
                    child: Transform.translate(
                      offset: Offset(0, view.offset),
                      child: CustomPaint(
                        size: PeekCardLayout.arrowSize,
                        painter: _ArrowPainter(palette.onSurface),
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

enum _Part { card, menu, arrow }

final class _CardPlacement extends MultiChildLayoutDelegate {
  _CardPlacement({
    required this.padding,
    required this.preferredHeight,
    required this.direction,
    required this.withMenu,
    required this.expanded,
  });

  final EdgeInsets padding;
  final double? preferredHeight;
  final TextDirection direction;
  final bool withMenu;
  final bool expanded;

  @override
  void performLayout(Size size) {
    Size? menu;
    if (hasChild(_Part.menu)) {
      menu = layoutChild(
        _Part.menu,
        BoxConstraints.loose(
          Size(size.width - 2 * PeekCardLayout.sideMargin, size.height / 2),
        ),
      );
      if (menu.isEmpty) menu = null;
    }
    final layout = PeekCardLayout.place(
      window: size,
      padding: padding,
      menu: withMenu ? (menu ?? Size.zero) : null,
      preferredHeight: preferredHeight,
      direction: direction,
    );
    final card = expanded ? Offset.zero & size : layout.card;
    layoutChild(_Part.card, BoxConstraints.tight(card.size));
    positionChild(_Part.card, card.topLeft);
    if (layout.menu case final rect? when hasChild(_Part.menu)) {
      positionChild(_Part.menu, rect.topLeft);
    }
    if (hasChild(_Part.arrow)) {
      layoutChild(_Part.arrow, BoxConstraints.tight(PeekCardLayout.arrowSize));
      positionChild(_Part.arrow, layout.arrow?.topLeft ?? Offset.zero);
    }
  }

  @override
  bool shouldRelayout(_CardPlacement oldDelegate) =>
      oldDelegate.padding != padding ||
      oldDelegate.preferredHeight != preferredHeight ||
      oldDelegate.direction != direction ||
      oldDelegate.withMenu != withMenu ||
      oldDelegate.expanded != expanded;
}

/// The arrow over a passive card that says a pull up opens it: a chevron.
final class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(3, size.height - 3)
        ..lineTo(size.width / 2, 3)
        ..lineTo(size.width - 3, size.height - 3),
      pen,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) => oldDelegate.color != color;
}

/// A press on a card's content, in the gesture arena as the card: it takes
/// the press as it lifts ([take]) or once held still for
/// `PeekTiming.cardContentHold`, unless the content (a scroll) took it
/// first.
final class _ContentPress implements GestureArenaMember {
  _ContentPress({
    required this.pointer,
    required this.at,
    required this.expandsOnLift,
  }) {
    _$entry = GestureBinding.instance.gestureArena.add(pointer, this);
    _$quick = Timer(PeekTiming.tapTimeout, () {});
    _$hold = Timer(PeekTiming.cardContentHold, () {
      if (!moved) _resolve(GestureDisposition.accepted);
    });
  }

  final int pointer;
  final Offset at;
  final bool expandsOnLift;

  /// Whether the press is still within the tap's timeout.
  bool get quick => _$quick?.isActive ?? false;
  Timer? _$quick;

  /// Whether the press went past the tap's slop.
  bool moved = false;

  GestureArenaEntry? _$entry;
  Timer? _$hold;
  // Null while the arena has not decided.
  bool? _$won;

  /// Takes the press for the card as it lifts; true unless the content
  /// took it first.
  bool take() {
    _resolve(GestureDisposition.accepted);
    final won = _$won ?? false;
    end();
    return won;
  }

  /// Lets the press go: the card wants nothing more of it.
  void end() {
    _$quick?.cancel();
    _$hold?.cancel();
    _$hold = null;
    if (_$won == null) _resolve(GestureDisposition.rejected);
    _$entry = null;
  }

  void _resolve(GestureDisposition disposition) {
    if (_$won != null) return;
    _$entry?.resolve(disposition);
  }

  @override
  void acceptGesture(int pointer) {
    _$won = true;
    _$hold?.cancel();
  }

  @override
  void rejectGesture(int pointer) {
    _$won = false;
    _$hold?.cancel();
  }
}
