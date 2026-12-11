import 'package:chat_ui/src/presence/send_action_indicator.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A send action as a line shows it: its words and the mark before them.
@immutable
final class ChatActivityLabel {
  /// [text] after [indicator]'s mark.
  const ChatActivityLabel(this.text, {required this.indicator});

  /// The words, without a trailing ellipsis ("typing", "Anna is typing").
  final String text;

  /// The looping mark before them.
  final SendActionAnimation indicator;

  @override
  bool operator ==(Object other) =>
      other is ChatActivityLabel &&
      other.text == text &&
      other.indicator == indicator;

  @override
  int get hashCode => Object.hash(text, indicator);

  @override
  String toString() => 'ChatActivityLabel($text, $indicator)';
}

/// Where a send action's line stands, which sets how its mark sits by the
/// words.
enum ChatActivityPlacement {
  /// A chat header's subtitle: the mark in the row's 18 high slot, the
  /// slot centred on the line (so a mark drawn low in its box, the round
  /// video's dot, sits as it does in a row), 4 before the words.
  header(4),

  /// A chat list row's preview line: the mark in an 18 high slot at the
  /// line's top (the recording arcs 1 lower, a shorter mark centred in the
  /// slot), 3 before the words.
  row(3);

  const ChatActivityPlacement(this.gap);

  /// From the mark's end to the words.
  final double gap;
}

/// A send action's line: [label]'s looping mark at the start, then its
/// words on one line cut with an ellipsis, both in [color].
///
/// Assistive technology reads the words; the mark is decoration.
class ChatActivityText extends StatelessWidget {
  /// [label] in [style] and [color], placed for [placement].
  const ChatActivityText({
    required this.label,
    required this.color,
    this.style,
    this.placement = ChatActivityPlacement.header,
    this.group = false,
    super.key,
  });

  /// What shows.
  final ChatActivityLabel label;

  /// The words' and the mark's colour.
  final Color color;

  /// The words' style over the chrome's base style; [color] wins.
  final TextStyle? style;

  /// Where the line stands.
  final ChatActivityPlacement placement;

  /// Whether the mark sits as in a group chat's header.
  final bool group;

  // The row's slot the mark sits in, and its offset in it.
  static const double _rowSlot = 18;

  double get _rowOffset => switch (label.indicator) {
    SendActionAnimation.record => 1,
    SendActionAnimation.round => 0,
    final other => (_rowSlot - other.size.height) / 2,
  };

  @override
  Widget build(BuildContext context) {
    final indicator = ExcludeSemantics(
      child: SendActionIndicator(
        animation: label.indicator,
        color: color,
        group: group,
      ),
    );
    final row = placement == ChatActivityPlacement.row;
    // The mark in its slot: at the slot's top for the marks drawn low in
    // their box, centred in it for the rest.
    final slotted = SizedBox(
      height: _rowSlot,
      child: Padding(
        padding: EdgeInsets.only(top: _rowOffset),
        child: Align(alignment: Alignment.topCenter, child: indicator),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: row
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        slotted,
        SizedBox(width: placement.gap),
        Flexible(
          child: Text(
            label.text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: ChromeTypography.of(
              context,
            ).merge(style).copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
