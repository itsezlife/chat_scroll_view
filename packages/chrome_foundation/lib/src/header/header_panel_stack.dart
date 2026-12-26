import 'dart:math' as math;

import 'package:chrome_foundation/src/glass/glass_surface.dart';
import 'package:chrome_foundation/src/header/header_panel_controller.dart';
import 'package:chrome_foundation/src/header/header_panel_row.dart';
import 'package:chrome_foundation/src/header/header_panel_style.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Draws what is behind a header panel stack's [rows], which it is sized by.
/// `controller.presence` is how much of the stack is there; [cornerRadius]
/// is the radius the rows are clipped to now.
typedef HeaderPanelCardBuilder =
    Widget Function(
      BuildContext context,
      HeaderPanelController controller,
      double cornerRadius,
      Widget rows,
    );

/// A **header panel stack** as it is drawn: the rows of [controller] on one
/// card, floating over the screen's list.
///
/// The screen lays it over its list under its header and insets the list by
/// `controller.height`, which moves with it on every frame. A row is built
/// again when the screen gives another [HeaderPanelRow] for it; between
/// those it follows what its own builder listens to.
///
/// A row that is leaving takes no touch and is not announced, so a burst of
/// taps on what took it away does nothing more. The card itself stops a
/// touch from reaching the list under it.
class HeaderPanelStack extends StatefulWidget {
  /// The stack of [controller].
  const HeaderPanelStack({
    required this.controller,
    this.style,
    this.cardBuilder,
    super.key,
  });

  /// The rows and where they are.
  final HeaderPanelController controller;

  /// The card's look; null is the platform's over a chat.
  final HeaderPanelStyle? style;

  /// Draws the card in place of the style's glass.
  final HeaderPanelCardBuilder? cardBuilder;

  @override
  State<HeaderPanelStack> createState() => _HeaderPanelStackState();
}

class _HeaderPanelStackState extends State<HeaderPanelStack> {
  // One widget a row, so a frame of the motion builds no row again.
  Map<Object, ({HeaderPanelRow row, Widget child})> _children = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.controller.speed = ChromeMotionScope.of(context).speed;
  }

  @override
  void didUpdateWidget(HeaderPanelStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    widget.controller.speed = ChromeMotionScope.of(context).speed;
    _children = {};
  }

  Widget _childOf(HeaderPanelRow row) {
    final cached = _children[row.id];
    if (cached != null && identical(cached.row, row)) return cached.child;
    final controller = widget.controller;
    final content = Builder(builder: row.builder);
    final child = switch (row.extent) {
      final extent? => SizedBox(height: extent, child: content),
      null => _Measured(
        onHeight: (height) => controller.measured(row.id, height),
        child: content,
      ),
    };
    _children[row.id] = (row: row, child: child);
    return child;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => _buildStack(context),
  );

  Widget _buildStack(BuildContext context) {
    final controller = widget.controller;
    final slots = controller.slots;
    final live = {for (final slot in slots) slot.row.id};
    _children.removeWhere((id, _) => !live.contains(id));

    final style = widget.style ?? HeaderPanelStyle.chat(defaultTargetPlatform);
    final rowsHeight = math.max<double>(0, controller.rowsHeight);
    final radius = math.min(style.cornerRadius, rowsHeight / 2);
    final padding = controller.policy.padding;
    final presence = controller.presence;

    final rows = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        height: rowsHeight,
        width: double.infinity,
        child: Stack(
          children: [
            for (final slot in slots)
              if (slot.separator > 0) _separator(context, slot, style),
            for (final slot in slots) _row(slot),
          ],
        ),
      ),
    );

    return SizedBox(
      height: controller.height.value,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          padding.left,
          padding.top * presence,
          padding.right,
          padding.bottom * presence,
        ),
        child: MetaData(
          behavior: HitTestBehavior.opaque,
          child:
              widget.cardBuilder?.call(context, controller, radius, rows) ??
              GlassSurface(
                material: style.material,
                cornerRadius: radius,
                opacity: presence,
                child: rows,
              ),
        ),
      ),
    );
  }

  Widget _separator(
    BuildContext context,
    HeaderPanelSlot slot,
    HeaderPanelStyle style,
  ) {
    final inset = style.separatorInset * (1 - slot.separator);
    final color = ChromeThemeScope.paletteOf(context).separator;
    return Positioned(
      key: ValueKey((#separator, slot.row.id)),
      top: slot.top,
      left: inset,
      right: inset,
      height: 1 / MediaQuery.devicePixelRatioOf(context),
      child: ColoredBox(
        color: color.withValues(alpha: color.a * slot.separator),
      ),
    );
  }

  Widget _row(HeaderPanelSlot slot) {
    final frame = slot.frame;
    final extent = slot.extent;
    return Positioned(
      key: ValueKey(slot.row.id),
      top: slot.top - frame.rise * (extent ?? 0),
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: slot.isLeaving,
        child: ExcludeSemantics(
          excluding: slot.isLeaving,
          child: Opacity(
            // Not measured yet: laid out, not drawn.
            opacity: extent == null ? 0 : frame.opacity.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: frame.scale,
              child: ClipRect(
                clipBehavior: frame.revealed < 1 ? Clip.hardEdge : Clip.none,
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: frame.revealed.clamp(0.0, 1.0),
                  child: _childOf(slot.row),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tells the height of its child after each frame that changed it.
class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.onHeight, required super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasured(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasured renderObject) =>
      renderObject.onHeight = onHeight;
}

class _RenderMeasured extends RenderProxyBox {
  _RenderMeasured(this.onHeight);

  ValueChanged<double> onHeight;
  double? _told;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _told) return;
    _told = height;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (attached && _told == height) onHeight(height);
    });
  }
}
