import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// Hands a bottom sheet's scrolling content and its header band to the
/// sheet's drag owner ([ChromeSheetDrag]), so a pull down closes the sheet
/// from either: past the content's top the drag moves the sheet, and a push
/// back up gives the pull back before the content scrolls again.
///
/// [builder] builds the scrollable with the physics it is given; a header
/// band above it is wrapped in [SheetDragArea]. Where no drag moves the
/// sheet the physics scroll as usual.
class SheetContentPull extends StatefulWidget {
  /// Pull physics for the scrollable [builder] builds.
  const SheetContentPull({required this.builder, super.key});

  /// Builds the content's scrollable with [ScrollPhysics] that feed the pull.
  final Widget Function(BuildContext context, ScrollPhysics physics) builder;

  @override
  State<SheetContentPull> createState() => _SheetContentPullState();
}

class _SheetContentPullState extends State<SheetContentPull> {
  final _pull = _Pull();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pull.sink = ChromeSheetDrag.maybeOf(context);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _PullPhysics(_pull));
}

/// A band that pulls its bottom sheet (a grab handle, a title): a vertical
/// drag on it moves the sheet and its release closes the sheet or springs
/// it back, by the sheet's rule.
class SheetDragArea extends StatelessWidget {
  /// A pulling band around [child].
  const SheetDragArea({required this.child, super.key});

  /// The band.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sink = ChromeSheetDrag.maybeOf(context);
    if (sink == null) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => sink.start(),
      onVerticalDragUpdate: (details) => sink.take(details.delta.dy),
      onVerticalDragEnd: (details) =>
          sink.release(details.velocity.pixelsPerSecond.dy),
      onVerticalDragCancel: () => sink.release(0),
      child: child,
    );
  }
}

/// The drag the content hands the sheet: how much of it the sheet holds.
final class _Pull {
  ChromeSheetDragSink? sink;

  /// How far the content's drag has pulled the sheet down.
  double pulled = 0;

  /// Whether a finger is dragging the content.
  bool dragging = false;
}

/// The content's scroll physics: a drag down at the content's top pulls the
/// sheet, a drag up first gives that pull back, and the release of a pull is
/// the sheet's (it springs back or closes), not a fling of the content.
class _PullPhysics extends ScrollPhysics {
  const _PullPhysics(this.pull, {super.parent});

  final _Pull pull;

  @override
  _PullPhysics applyTo(ScrollPhysics? ancestor) => _PullPhysics(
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
