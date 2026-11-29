import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/layout/media_corner_radii.dart';
import 'package:message_media/src/state/message_media_state.dart';

/// How a video's cell draws how far it was watched (`MediaItemState
/// .watched`): a thin track along the cell's bottom edge, its watched part
/// filled, both inside the cell's corners.
///
/// | | Android | iOS |
/// | --- | --- | --- |
/// | Height | 3 | 3 |
/// | Track | white at 0.35 | white at 0.5 |
/// | Watched part | the chat's accent, its end rounded 2, starting 2 before the edge | `#0A84FF`, square |
/// | Shown for | a video of 10 s or more, watched past its start and short of its end (below 0.999) | a video longer than 1 s, wherever it was left |
///
/// The desktop draws no watch progress in the chat (its slot is null).
/// The bar fades with the cell's controls (a spoiler's reveal, the viewer
/// over the item).
@immutable
final class MediaWatchBarStyle {
  /// A bar of the given look.
  const MediaWatchBarStyle({
    required this.height,
    required this.trackColor,
    required this.minDuration,
    this.fillColor,
    this.fillRadius = 0,
    this.fillLead = 0,
    this.hidesAtEnds = false,
  });

  /// Android's.
  static const MediaWatchBarStyle $Android = MediaWatchBarStyle(
    height: 3,
    trackColor: Color(0x59FFFFFF),
    minDuration: Duration(seconds: 10),
    fillRadius: 2,
    fillLead: 2,
    hidesAtEnds: true,
  );

  /// iOS's.
  static const MediaWatchBarStyle $IOS = MediaWatchBarStyle(
    height: 3,
    trackColor: Color(0x80FFFFFF),
    fillColor: Color(0xFF0A84FF),
    minDuration: Duration(seconds: 1, microseconds: 1),
  );

  /// The bar's height, in logical pixels.
  final double height;

  /// The whole track.
  final Color trackColor;

  /// The watched part; null is the chrome palette's accent.
  final Color? fillColor;

  /// The radius of the watched part's corners.
  final double fillRadius;

  /// How far before the cell's leading edge the watched part starts, so
  /// only its trailing end shows rounded.
  final double fillLead;

  /// The shortest video that shows a bar.
  final Duration minDuration;

  /// Whether a video left at its very start (0) or at its end (0.999 and
  /// on) shows no bar.
  final bool hidesAtEnds;

  /// The share [watched] shows, or null when it shows no bar.
  double? fractionOf(MediaWatchPosition? watched) {
    if (watched == null || watched.duration < minDuration) return null;
    final fraction = watched.fraction;
    if (hidesAtEnds && (fraction <= 0 || fraction >= 0.999)) return null;
    return fraction;
  }

  @override
  bool operator ==(Object other) =>
      other is MediaWatchBarStyle &&
      other.height == height &&
      other.trackColor == trackColor &&
      other.fillColor == fillColor &&
      other.fillRadius == fillRadius &&
      other.fillLead == fillLead &&
      other.minDuration == minDuration &&
      other.hidesAtEnds == hidesAtEnds;

  @override
  int get hashCode => Object.hash(
    height,
    trackColor,
    fillColor,
    fillRadius,
    fillLead,
    minDuration,
    hidesAtEnds,
  );
}

/// The watch progress of one video cell, [fraction] of its width filled,
/// drawn as [style] says along the bottom of the box it is given, inside
/// [radii].
class MediaWatchBar extends StatelessWidget {
  /// A bar at [fraction].
  const MediaWatchBar({
    required this.fraction,
    required this.style,
    this.radii = MediaCornerRadii.zero,
    super.key,
  });

  /// The share watched, 0 to 1.
  final double fraction;

  /// The look.
  final MediaWatchBarStyle style;

  /// The cell's corners, which clip the bar.
  final MediaCornerRadii radii;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ClipRRect(
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(radii.topLeft),
        topRight: Radius.circular(radii.topRight),
        bottomLeft: Radius.circular(radii.bottomLeft),
        bottomRight: Radius.circular(radii.bottomRight),
      ),
      child: CustomPaint(
        size: Size.infinite,
        painter: _WatchPainter(
          fraction: fraction.clamp(0, 1),
          style: style,
          fill: style.fillColor ?? ChromeThemeScope.paletteOf(context).accent,
        ),
      ),
    ),
  );
}

class _WatchPainter extends CustomPainter {
  const _WatchPainter({
    required this.fraction,
    required this.style,
    required this.fill,
  });

  final double fraction;
  final MediaWatchBarStyle style;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height - style.height;
    canvas.drawRect(
      Rect.fromLTWH(0, top, size.width, style.height),
      Paint()..color = style.trackColor,
    );
    final watched = size.width * fraction;
    // From the left edge in every direction, as on every platform.
    final part = Rect.fromLTRB(-style.fillLead, top, watched, size.height);
    final paint = Paint()..color = fill;
    if (style.fillRadius > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(part, Radius.circular(style.fillRadius)),
        paint,
      );
    } else {
      canvas.drawRect(part, paint);
    }
  }

  @override
  bool shouldRepaint(_WatchPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.style != style ||
      oldDelegate.fill != fill;
}
