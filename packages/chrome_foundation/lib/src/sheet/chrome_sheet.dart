import 'dart:math' as math;

import 'package:chrome_foundation/src/sheet/chrome_sheet_content_pull.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:flutter/widgets.dart';

/// The standard **bottom sheet** surface: a rounded top over the palette's
/// surface, an optional grab handle and header, and a body that scrolls when
/// it outgrows the room, all wired to the sheet's pull.
///
/// A pull down closes the sheet from anywhere on it, with no code at the
/// site: the handle and the header are a [ChromeSheetDragArea], and the body
/// scrolls with [ChromeSheetContentPull]'s physics (past its top the drag
/// moves the sheet; a push back up gives the pull back first). The route
/// (`ChromeSheetRoute.show`) owns the rule; a route opened with
/// `draggable: false` leaves the sheet still.
///
/// The body is laid out at its own height up to the room left under the
/// status bar ([topGap] below it); its end clears the bottom safe area. A
/// body that is its own scrollable (a lazy list) uses [ChromeSheet.builder]
/// and gets the physics to give it, so it is never nested in a second
/// scrollable.
class ChromeSheet extends StatelessWidget {
  /// A sheet whose [child] scrolls inside it, padded by [padding].
  const ChromeSheet({
    required Widget child,
    this.header,
    this.grabHandle = false,
    this.padding = EdgeInsets.zero,
    this.color,
    this.radius = defaultRadius,
    this.maxWidth = double.infinity,
    super.key,
  }) : _child = child,
       _builder = null;

  /// A sheet whose body is the scrollable [builder] builds with the pull's
  /// physics; the scrollable pads its own end by the bottom safe area
  /// (`MediaQuery.paddingOf(context).bottom`), and [padding] is not used.
  const ChromeSheet.builder({
    required ChromeSheetScrollableBuilder builder,
    this.header,
    this.grabHandle = false,
    this.color,
    this.radius = defaultRadius,
    this.maxWidth = double.infinity,
    super.key,
  }) : _child = null,
       _builder = builder,
       padding = EdgeInsets.zero;

  /// The corner radius of the sheet's top unless given.
  static const double defaultRadius = 12;

  /// The gap kept between the sheet's top and the status bar.
  static const double topGap = 24;

  /// The band above the body (a title, actions), part of the drag band.
  final Widget? header;

  /// Whether a grab handle tops the sheet, part of the drag band.
  final bool grabHandle;

  /// The body's padding inside its scroll; the bottom safe area is added.
  final EdgeInsets padding;

  /// The surface's fill; the palette's `surface` when null.
  final Color? color;

  /// The radius of the sheet's top corners.
  final double radius;

  /// The widest the sheet grows on a wide window.
  final double maxWidth;

  final Widget? _child;
  final ChromeSheetScrollableBuilder? _builder;

  @override
  Widget build(BuildContext context) {
    final fill = color ?? ChromeThemeScope.paletteOf(context).surface;
    final safe = MediaQuery.paddingOf(context);
    final band = switch ((grabHandle, header)) {
      (false, null) => null,
      (true, null) => const ChromeSheetGrabHandle(),
      (false, final header?) => header,
      (true, final header?) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [const ChromeSheetGrabHandle(), header],
      ),
    };
    final body = ChromeSheetContentPull(
      builder: switch (_builder) {
        final builder? => builder,
        null => (context, physics) => SingleChildScrollView(
          physics: physics,
          padding: padding.copyWith(bottom: padding.bottom + safe.bottom),
          child: _child,
        ),
      },
    );
    return LayoutBuilder(
      builder: (context, constraints) => ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: math.max(0, constraints.maxHeight - safe.top - topGap),
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
          ),
          // The sheet's top never reaches the status bar, so nothing in it
          // pads by it (a list in the body would otherwise start with a
          // status bar's gap).
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (band case final band?) ChromeSheetDragArea(child: band),
                Flexible(child: body),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The short bar at a sheet's top that says it can be pulled: 36 × 4 in the
/// palette's muted ink, 8 px under the sheet's edge.
class ChromeSheetGrabHandle extends StatelessWidget {
  /// A grab handle.
  const ChromeSheetGrabHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 8),
      width: 36,
      height: 4,
      decoration: BoxDecoration(
        color: ChromeThemeScope.paletteOf(
          context,
        ).onSurfaceMuted.withValues(alpha: 0.4),
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
    ),
  );
}
