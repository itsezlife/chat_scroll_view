import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_scroll/chat_selection_allowed.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_selection_policy.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_message_theme.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_theme.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_selection_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Snapshot handed to a [ChatSelectionChromeBuilder] each animation frame.
@immutable
final class ChatSelectionChromeState {
  /// Creates a chrome snapshot for message [id].
  const ChatSelectionChromeState({
    required this.id,
    required this.modeProgress,
    required this.selectProgress,
    required this.isSelectionMode,
    required this.isSelected,
    required this.showsCheck,
    required this.onTap,
    required this.onLongPress,
    this.staysInPlace = false,
    this.policy = const ChatSelectionPolicy.mobile(),
    this.canPerformActions = true,
  });

  /// Message id this row represents.
  final int id;

  /// 0 → selection mode closed, 1 → fully open. Animates on enter / exit.
  final double modeProgress;

  /// 0 → not selected, 1 → selected.
  ///
  /// Frozen at its last value while [isSelectionMode] is false so `clear()`
  /// and last-item toggle do not play an unselect animation — the check
  /// rides the mode collapse instead. A paint that must be gone once
  /// selection ends (a tint, a recolour) reads [overlayProgress], which the
  /// mode collapse takes to 0; this value alone leaves it on.
  final double selectProgress;

  /// Live controller flag (not frozen).
  final bool isSelectionMode;

  /// Live controller flag (not frozen). Prefer [selectProgress] for paint.
  final bool isSelected;

  /// Whether bundled chrome should paint the check control.
  ///
  /// False for [ChatSelectionAllowed.gutterOnly]: the mode gutter still
  /// opens so the body shifts, but the circle is omitted.
  final bool showsCheck;

  /// Whether the row makes no room for a check that slides in beside it
  /// ([ChatSelectionAllowed.stays]).
  final bool staysInPlace;

  /// Host tap handler (toggle while in selection mode).
  final VoidCallback onTap;

  /// Host long-press handler (enter selection).
  final VoidCallback onLongPress;

  /// Active selection policy governing this row's selection behavior.
  final ChatSelectionPolicy policy;

  /// Whether host chrome actions (profile open, media open, sender name) may
  /// run. When `false` under mobile **selection policy**, suppress those
  /// actions so row toggles / **text selection** own the surface. Desktop
  /// keeps this `true`. Engine markdown **tap highlight** / inline hits use
  /// the selection facade separately ([ChatSelectionController.allowsInlineTapHighlight]).
  final bool canPerformActions;

  /// Combined overlay strength in 0..1 — fade a row tint with both axes.
  double get overlayProgress => modeProgress * selectProgress;
}

/// Builds selection chrome around the already-built message [child].
///
/// Pass a stable tear-off. Use [ChatSelectionChromeState.selectProgress] /
/// [ChatSelectionChromeState.overlayProgress] for paint so freeze-on-exit
/// works; [ChatSelectionChromeState.isSelected] is the live set and drops
/// immediately on `ChatSelectionController.clear`.
typedef ChatSelectionChromeBuilder =
    Widget Function(
      BuildContext context,
      ChatSelectionChromeState state,
      Widget child,
    );

/// Bundled checkbox + row-tint chrome. Restyle via [ChatSelectionThemeData].
///
/// Adapts to [ChatSelectionChromeState.policy]:
/// - Under mobile policy: slides the checkbox in from the start side, and moves
///   the message by the same way unless it stays in place
///   ([ChatSelectionChromeState.staysInPlace]).
/// - Under desktop policy: leaves the message body stationary and fades/scales
///   the checkbox in place at the trailing edge.
///
/// The message is laid out once, for the row as wide as it is, and is the same
/// element with the mode and without: the motion only moves what is painted.
///
/// The selected-row tint is painted **outside** the check's clip. Clipping the
/// tint to the row box was cutting its anti-aliased edges and leaving a
/// hairline of the chat background between abutting selected rows.
class DefaultSelectionChrome extends StatelessWidget {
  /// Wraps [child] with the bundled selection visuals for [state].
  const DefaultSelectionChrome({
    required this.state,
    required this.child,
    this.forceDesktop,
    super.key,
  });

  /// Explicit mobile variant (the check slides in at the start side).
  const DefaultSelectionChrome.mobile({
    required this.state,
    required this.child,
    super.key,
  }) : forceDesktop = false;

  /// Explicit desktop variant (leaves message body stationary, trailing check).
  const DefaultSelectionChrome.desktop({
    required this.state,
    required this.child,
    super.key,
  }) : forceDesktop = true;

  /// Stable default for [ChatScrollView.selectionChromeBuilder].
  ///
  /// Adapts automatically to [ChatSelectionChromeState.policy].
  static Widget wrap(
    BuildContext context,
    ChatSelectionChromeState state,
    Widget child,
  ) => DefaultSelectionChrome(state: state, child: child);

  /// Animated selection snapshot from [SelectableMessage].
  final ChatSelectionChromeState state;

  /// Message body — built once by the host and passed through [AnimatedBuilder].
  final Widget child;

  /// Optional override to pin desktop or mobile chrome styling regardless of
  /// [ChatSelectionChromeState.policy].
  final bool? forceDesktop;

  @override
  Widget build(BuildContext context) {
    final theme = ChatScrollTheme.selectionOf(context);
    final scheme = Theme.of(context).colorScheme;
    final m = state.modeProgress.clamp(0.0, 1.0);
    final s = state.selectProgress.clamp(0.0, 1.0);
    final accent = theme.checkAccent ?? scheme.primary;
    final overlay = state.overlayProgress.clamp(0.0, 1.0);
    // Prefer host [selectedTint] including its alpha (the selected-background
    // wash is blue at ~0x28). Opaque / null tint falls back to accent at
    // [ChatSelectionThemeData.defaultTintOpacity] — not brand green @ 13%,
    // which disappears on light scaffolds.
    final peakTint = switch (theme.selectedTint) {
      final Color c when c.a < 1.0 - 1e-4 => c,
      final Color c => c.withValues(
        alpha: ChatSelectionThemeData.defaultTintOpacity,
      ),
      null => accent.withValues(
        alpha: ChatSelectionThemeData.defaultTintOpacity,
      ),
    };

    final isDesktop =
        forceDesktop ?? state.policy.positionsSelectionCheckAtTrailingEdge;
    final layout = ChatScrollTheme.messageOf(context);
    final slot = theme.slotWidth;
    // The room the check needs beside the column; there is none without.
    bool fits(double width) =>
        isDesktop ||
        layout.selectionGutterFits(viewportWidth: width, slotWidth: slot);

    return _SelectionRow(
      layout: isDesktop ? _TrailingCheck(theme, layout) : _StartCheck(theme),
      direction: Directionality.of(context),
      mode: m,
      // In a wide view every row stands in one column, the user's own too, and
      // all of them move together.
      moves: (width) =>
          !isDesktop &&
          fits(width) &&
          !(state.staysInPlace &&
              layout.columnAlignment(viewportWidth: width, outgoing: true) ==
                  AlignmentDirectional.centerEnd),
      body: child,
      tint: overlay > 0.0 && !isDesktop
          ? IgnorePointer(
              child: ColoredBox(
                key: const ValueKey<String>('chatSelectionTint'),
                color: Color.lerp(const Color(0x00000000), peakTint, overlay)!,
              ),
            )
          : null,
      check: m > 0.0 && state.showsCheck
          ? LayoutBuilder(
              builder: (context, constraints) => fits(constraints.maxWidth)
                  ? IgnorePointer(
                      child: Opacity(
                        opacity: isDesktop ? m : 1,
                        child: CustomPaint(
                          key: const ValueKey<String>('chatSelectionCheck'),
                          size: Size.square(theme.checkSize),
                          painter: _CheckPainter(
                            select: s,
                            accent: accent,
                            ring: theme.checkRing,
                            checkmark: theme.checkmark,
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            )
          : null,
    );
  }
}

/// Where the check stands in its row.
sealed class _CheckPlace {
  const _CheckPlace(this.theme);

  final ChatSelectionThemeData theme;

  /// The room under it.
  static const double bottom = 6;

  /// How far its start edge is from the start side of a row [width] wide, with
  /// the mode open by [mode].
  double startIn(double width, double mode);
}

/// In the slot that slides in at the start side.
final class _StartCheck extends _CheckPlace {
  const _StartCheck(super.theme);

  @override
  double startIn(double width, double mode) =>
      theme.slotWidth * (mode - 1) + (theme.slotWidth - theme.checkSize) / 2;
}

/// Past the end of the message column.
final class _TrailingCheck extends _CheckPlace {
  const _TrailingCheck(super.theme, this.layout);

  final ChatMessageThemeData layout;

  @override
  double startIn(double width, double mode) {
    final margin = theme.checkTrailingMargin;
    final slack = width.isFinite ? layout.endSlack(width) : 0.0;
    return width -
        theme.checkSize -
        math.max(margin, slack - theme.checkSize - margin);
  }
}

enum _RowPart { tint, body, check }

/// A message with its selection's tint under it and the check beside it.
class _SelectionRow
    extends SlottedMultiChildRenderObjectWidget<_RowPart, RenderBox> {
  const _SelectionRow({
    required this.layout,
    required this.direction,
    required this.mode,
    required this.moves,
    required this.body,
    required this.tint,
    required this.check,
  });

  final _CheckPlace layout;
  final TextDirection direction;
  final double mode;

  /// Whether the body moves by the check's slot in a view so wide.
  final bool Function(double width) moves;
  final Widget body;
  final Widget? tint;
  final Widget? check;

  @override
  Iterable<_RowPart> get slots => _RowPart.values;

  @override
  Widget? childForSlot(_RowPart slot) => switch (slot) {
    _RowPart.tint => tint,
    _RowPart.body => body,
    _RowPart.check => check,
  };

  @override
  _RenderSelectionRow createRenderObject(BuildContext context) =>
      _RenderSelectionRow()..update(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSelectionRow renderObject,
  ) => renderObject.update(this);
}

class _RenderSelectionRow extends RenderBox
    with SlottedContainerRenderObjectMixin<_RowPart, RenderBox> {
  late _CheckPlace _layout;
  late bool Function(double width) _moves;
  TextDirection _direction = TextDirection.ltr;
  double _mode = 0;

  /// Only where things are painted follows the mode: no layout.
  void update(_SelectionRow widget) {
    _layout = widget.layout;
    _mode = widget.mode;
    _moves = widget.moves;
    _direction = widget.direction;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  RenderBox? get _body => childForSlot(_RowPart.body);
  RenderBox? get _tint => childForSlot(_RowPart.tint);
  RenderBox? get _check => childForSlot(_RowPart.check);

  @override
  Iterable<RenderBox> get children => [?_tint, ?_body, ?_check];

  Offset _offsetOf(RenderBox child) {
    final width = constraints.maxWidth;
    final ltr = _direction == TextDirection.ltr;
    if (identical(child, _body)) {
      final way = _mode > 0 && _moves(width)
          ? _layout.theme.slotWidth * _mode
          : 0.0;
      return Offset(ltr ? way : -way, 0);
    }
    if (identical(child, _check)) {
      final start = _layout.startIn(size.width, _mode);
      return Offset(
        ltr ? start : size.width - start - child.size.width,
        size.height - _CheckPlace.bottom - child.size.height,
      );
    }
    return Offset.zero;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _body?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _body?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _body?.getMinIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _body?.getMaxIntrinsicHeight(width) ?? 0;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _body?.getDryLayout(constraints) ?? constraints.smallest;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _body?.getDistanceToActualBaseline(baseline);

  @override
  void performLayout() {
    final body = _body;
    body?.layout(constraints, parentUsesSize: true);
    size = body?.size ?? constraints.smallest;
    _tint?.layout(BoxConstraints.tight(size));
    _check?.layout(
      BoxConstraints(maxWidth: constraints.maxWidth),
      parentUsesSize: true,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_tint case final tint?) context.paintChild(tint, offset);
    if (_body case final body?) {
      context.paintChild(body, offset + _offsetOf(body));
    }
    // On its way in it is past the row's start side.
    if (_check case final check?) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        (context, offset) =>
            context.paintChild(check, offset + _offsetOf(check)),
        oldLayer: _clip.layer,
      );
    } else {
      _clip.layer = null;
    }
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _offsetOf(child);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [?_check, ?_body]) {
      final hit = result.addWithPaintOffset(
        offset: _offsetOf(child),
        position: position,
        hitTest: (result, local) => child.hitTest(result, position: local),
      );
      if (hit) return true;
    }
    return false;
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter({
    required this.select,
    required this.accent,
    required this.ring,
    required this.checkmark,
  });

  final double select;
  final Color accent;
  final Color ring;
  final Color checkmark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 1.5;

    // Ring — lerps from neutral grey to the accent as the message is selected.
    final ringColor = Color.lerp(ring, accent, select)!;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ringColor,
    );

    if (select <= 0.0) return;

    // Filled disc.
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = accent.withValues(alpha: accent.a * select),
    );

    // Checkmark — pops in with a slight overshoot.
    final scale = Curves.easeOutBack.transform(select);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(scale);
    final tick = Path()
      ..moveTo(-4.5, 0.5)
      ..lineTo(-1.5, 3.7)
      ..lineTo(5, -3.5);
    canvas
      ..drawPath(
        tick,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = checkmark,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.select != select ||
      old.accent != accent ||
      old.ring != ring ||
      old.checkmark != checkmark;
}
