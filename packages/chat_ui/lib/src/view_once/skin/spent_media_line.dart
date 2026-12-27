import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageChangeParams;
import 'package:chat_ui/src/view_once/spent_media_words.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeStringsScope, ChromeTypography;
import 'package:content_model/content_model.dart' show MediaItemKind;
import 'package:flutter/widgets.dart';

/// How the line of a message whose media is gone looks, and how its row turns
/// into it.
@immutable
final class SpentMediaStyle {
  /// A pill of [fill] with [text] on it: the chat's service colours.
  const SpentMediaStyle({
    required this.fill,
    required this.text,
    this.radius = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    this.fontSize = 13,
    this.fontWeight = FontWeight.w600,
    this.turn = ChatMessageChangeParams.duration,
    this.turnCurve = ChatMessageChangeParams.curve,
  });

  /// The pill.
  final Color fill;

  /// Its words.
  final Color text;

  /// Its corners.
  final double radius;

  /// Around the words.
  final EdgeInsets padding;

  /// Around the pill.
  final EdgeInsets margin;

  /// The size of the words.
  final double fontSize;

  /// Their weight.
  final FontWeight fontWeight;

  /// How long the row takes to turn: it gives up its height while the line
  /// comes in.
  final Duration turn;

  /// How the height goes.
  final Curve turnCurve;

  @override
  bool operator ==(Object other) =>
      other is SpentMediaStyle &&
      other.fill == fill &&
      other.text == text &&
      other.radius == radius &&
      other.padding == padding &&
      other.margin == margin &&
      other.fontSize == fontSize &&
      other.fontWeight == fontWeight &&
      other.turn == turn &&
      other.turnCurve == turnCurve;

  @override
  int get hashCode => Object.hash(
    fill,
    text,
    radius,
    padding,
    margin,
    fontSize,
    fontWeight,
    turn,
    turnCurve,
  );
}

/// The line in place of a message's media that went once it was opened, in the
/// middle of the chat ("Expired voice message").
class SpentMediaLine extends StatelessWidget {
  /// The line of an item of [kind].
  const SpentMediaLine({required this.kind, required this.style, super.key});

  /// What was there.
  final MediaItemKind kind;

  /// How it looks.
  final SpentMediaStyle style;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: Padding(
      padding: style.margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: style.fill,
          borderRadius: BorderRadius.circular(style.radius),
        ),
        child: Padding(
          padding: style.padding,
          child: Text(
            SpentMediaWords.ofItem(
              kind,
              ChromeStringsScope.viewOnceOf(context).spent,
            ),
            textAlign: TextAlign.center,
            style: ChromeTypography.of(context).copyWith(
              color: style.text,
              fontSize: style.fontSize,
              fontWeight: style.fontWeight,
            ),
          ),
        ),
      ),
    ),
  );
}
