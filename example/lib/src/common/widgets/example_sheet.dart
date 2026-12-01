import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';

/// The example's bottom sheet: the chrome sheet route
/// ([ChromeSheetRoute]) with a plain surface, for the demo's own sheets
/// (debug switches, link actions, a paste's preview).
///
/// The page reads the chrome face (the route's [ChromeSheetRoot]); the
/// surface is a [Material], so the content's buttons, switches and chips
/// work as on a screen. Content taller than the room left under the status
/// bar and above the keyboard scrolls inside the sheet, and its end clears
/// the bottom safe area. A tap on the barrier closes the sheet, and so does
/// a pull down: past the content's top the drag moves the sheet (one pull
/// with the route's [ChromeSheetDrag]), and a push back up gives it back
/// before the content scrolls again.
class ExampleSheet extends StatefulWidget {
  /// A sheet around [child].
  const ExampleSheet({required this.child, super.key});

  /// The content, laid out at its own height up to the room there is.
  final Widget child;

  /// How long the sheet takes to slide up.
  static const Duration openDuration = Duration(milliseconds: 300);

  /// How long the sheet takes to slide down.
  static const Duration closeDuration = Duration(milliseconds: 200);

  /// The gap kept between the sheet's top and the status bar.
  static const double topGap = 24;

  /// The widest the sheet grows on a wide window.
  static const double maxWidth = 640;

  /// How a pull down closes the sheet.
  static const ChromeSheetDragSpec drag = ChromeSheetDragSpec(
    dismissDistance: 96,
    dismissVelocity: 700,
    springBack: closeDuration,
  );

  /// Pushes the sheet [builder] builds over [context]'s navigator;
  /// completes with what the sheet pops, once it has gone.
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) => ChromeSheetRoute.show<T>(
    context,
    opening: const ChromeSheetOpening.slide(
      open: openDuration,
      close: closeDuration,
    ),
    barrierColor: Colors.black54,
    drag: drag,
    settings: settings,
    builder: (context) => ExampleSheet(child: Builder(builder: builder)),
  );

  @override
  State<ExampleSheet> createState() => _ExampleSheetState();
}

class _ExampleSheetState extends State<ExampleSheet> {
  final _pull = _ContentPull();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pull.sink = ChromeSheetDrag.maybeOf(context);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final padding = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, constraints) => ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: ExampleSheet.maxWidth,
          maxHeight: math.max(
            0,
            constraints.maxHeight - padding.top - ExampleSheet.topGap,
          ),
        ),
        child: Material(
          color: colors.surfaceContainerLow,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: SingleChildScrollView(
            physics: _ContentPullPhysics(_pull),
            padding: EdgeInsets.only(top: 8, bottom: padding.bottom + 8),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// The drag the content hands the sheet: how much of it the sheet holds.
final class _ContentPull {
  ChromeSheetDragSink? sink;

  /// How far the content's drag has pulled the sheet down.
  double pulled = 0;

  /// Whether a finger is dragging the content.
  bool dragging = false;
}

/// The content's scroll physics: a drag down at the content's top pulls the
/// sheet, a drag up first gives that pull back, and the release of a pull is
/// the sheet's (it springs back or closes), not a fling of the content.
class _ContentPullPhysics extends ScrollPhysics {
  const _ContentPullPhysics(this.pull, {super.parent});

  final _ContentPull pull;

  @override
  _ContentPullPhysics applyTo(ScrollPhysics? ancestor) => _ContentPullPhysics(
    pull,
    parent: buildParent(
      const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
    )?.applyTo(ancestor),
  );

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    final sink = pull.sink;
    if (sink == null) return super.applyPhysicsToUserOffset(position, offset);
    if (!pull.dragging) {
      pull.dragging = true;
      sink.start();
    }
    // The finger's sign: positive is down. Down, the content scrolls to its
    // top and the rest of the drag pulls the sheet; up, the sheet gives its
    // pull back first.
    final pulling = switch (offset) {
      > 0 => math.max<double>(
        0,
        offset - (position.pixels - position.minScrollExtent),
      ),
      < 0 when pull.pulled > 0 => offset,
      _ => 0.0,
    };
    if (pulling == 0) return super.applyPhysicsToUserOffset(position, offset);
    final taken = sink.take(pulling);
    pull.pulled += taken;
    return super.applyPhysicsToUserOffset(position, offset - taken);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (pull.dragging) {
      pull.dragging = false;
      if (pull.sink case final sink? when pull.pulled > 0) {
        pull.pulled = 0;
        // A scroll velocity is positive towards the content's end, a finger
        // moving up; the sheet reads the finger's.
        if (sink.release(-velocity)) return null;
      }
    }
    return super.createBallisticSimulation(position, velocity);
  }
}
