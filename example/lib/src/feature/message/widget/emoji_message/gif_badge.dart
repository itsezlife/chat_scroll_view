import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:flutter/material.dart';

/// The label a desktop chat shows over a GIF message while the pointer is on
/// it (and over the user's own last one): "GIF" in a dark pill at the GIF's
/// top start corner.
///
/// 13 px regular text, padded 8 by 2, its corners half its height, [inset] in
/// from the GIF's corner, in the colours of [MessageMediaTokens].
class GifBadge extends StatelessWidget {
  /// The badge.
  const GifBadge({super.key});

  /// How far the badge sits in from the GIF's top and start edges.
  static const double inset = 4;

  /// The text.
  static const String label = 'GIF';

  /// The text's size.
  static const double fontSize = 13;

  /// The padding around the text.
  static const EdgeInsets padding = EdgeInsets.symmetric(
    horizontal: 8,
    vertical: 2,
  );

  @override
  Widget build(BuildContext context) {
    final tokens = MessageTokensScope.of(context).media;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: tokens.gifBadge,
          shape: const StadiumBorder(),
        ),
        child: Padding(
          padding: padding,
          child: Text(
            label,
            maxLines: 1,
            style: DefaultTextStyle.of(context).style.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.w400,
              color: tokens.foreground,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}
