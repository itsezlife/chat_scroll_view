import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

/// Count pill for side-control FABs (page-down unread, search hits, …): a
/// [ChromeCounterBadge] under the side control's motion
/// ([ChromeCounterMotion.sideControl]), centred in the full width it is
/// given so a width change never reflows the slot.
///
/// Count changes animate: appear (scale with overshoot, a count the pill is
/// built with too), dismiss (scale down), replace (width lerp, the changed
/// digits sliding 13 within the pill, stable digits still, a light pop on
/// increase). Jumps larger than 99 show at once.
class ChatSideControlCounter extends StatelessWidget {
  /// Creates an animated count pill (`0` collapses).
  const ChatSideControlCounter({required this.count, this.seamKey, super.key});

  /// Displayed count; `≤ 0` hides the pill.
  final int count;

  /// Optional semantics / test seam: an invisible text of the count while
  /// it shows.
  final Key? seamKey;

  /// Painted pill height (logical px).
  static const double height = 23;

  /// The pill's colour.
  static const Color background = Color(0xFF229AF0);

  /// The digits' colour.
  static const Color foreground = Color(0xFFFFFFFF);

  static TextStyle get _textStyle {
    const base = TextStyle(
      color: foreground,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    );
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => base.copyWith(fontFamily: 'sans-serif-medium'),
      _ => base.copyWith(
        fontFamily: 'Roboto',
        fontFamilyFallback: const ['SF Pro Text', 'Helvetica Neue', 'Arial'],
      ),
    };
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: height,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ChromeCounterBadge(
          count: count,
          fill: background,
          textStyle: _textStyle,
          height: height,
          // The pill is the digits' slot (at least 12) and 11 more.
          padding: 5.5,
          minTextWidth: 12,
          motion: ChromeCounterMotion.sideControl,
          anchor: ChromeCounterAnchor.center,
        ),
        if (count > 0)
          Center(
            child: Text(
              '$count',
              key: seamKey,
              style: _textStyle.copyWith(color: const Color(0x00000000)),
            ),
          ),
      ],
    ),
  );
}
