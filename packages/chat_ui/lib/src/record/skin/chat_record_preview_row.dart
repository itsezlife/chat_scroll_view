import 'package:chat_ui/src/record/skin/record_round_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The row of a recorded take that waits, whatever was recorded: the button
/// that throws it away and beside it the trim line, placed by [spec].
///
/// `ChatRecordPreview` and `ChatRecordRoundPreview` are made of it.
class ChatRecordPreviewRow extends StatelessWidget {
  /// Places [delete] and [line].
  const ChatRecordPreviewRow({
    required this.spec,
    required this.delete,
    required this.line,
    this.resume,
    super.key,
  });

  /// Where the two are.
  final RecordTrimSpec spec;

  /// The button that throws the take away.
  final Widget delete;

  /// The trim line.
  final Widget line;

  /// The button that goes on with the recording, at the end of the row; null
  /// where it is over the record button, or where nothing can go on.
  final Widget? resume;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: spec.buttonSize,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        PositionedDirectional(
          start: spec.start,
          end: spec.end + (resume == null ? 0 : spec.buttonSize),
          top: (spec.buttonSize - spec.height) / 2,
          height: spec.height,
          child: line,
        ),
        PositionedDirectional(
          start: 0,
          top: 0,
          width: spec.buttonSize,
          height: spec.buttonSize,
          child: delete,
        ),
        if (resume case final resume?)
          PositionedDirectional(
            end: 0,
            top: 0,
            width: spec.buttonSize,
            height: spec.buttonSize,
            child: resume,
          ),
      ],
    ),
  );
}

/// One of the stock buttons at the ends of that row.
class ChatRecordPreviewButton extends StatelessWidget {
  /// The button of [spec] with [icon], spoken as [label].
  const ChatRecordPreviewButton({
    required this.spec,
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  /// The one that throws the take away.
  ChatRecordPreviewButton.delete(
    BuildContext context, {
    required this.spec,
    required this.onTap,
    super.key,
  }) : icon = spec.deleteIcon,
       label = ChromeStringsScope.recordOf(context).delete;

  /// How large it is.
  final RecordTrimSpec spec;

  /// Its glyph.
  final ChromeIconId icon;

  /// What it does, for a screen reader.
  final String label;

  /// Does it.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = ChromeThemeScope.recordOf(context).bin;
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: ChromeInk(
        color: color.withValues(alpha: 0.12),
        circleRadius: spec.buttonSize / 2,
        onTap: onTap,
        child: Center(
          child: ChromeIcon(icon, size: spec.iconSize, color: color),
        ),
      ),
    );
  }
}
