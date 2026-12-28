import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A row of a sound picker: something at its start, words, and the press.
class SoundPickerTile extends StatelessWidget {
  /// A row of [view] with [words].
  const SoundPickerTile({
    required this.view,
    required this.words,
    required this.leading,
    required this.leadingCenter,
    required this.onTap,
    this.color,
    this.detail,
    super.key,
  });

  /// What it is of.
  final SoundPickerView view;

  /// Its words, on one line.
  final String words;

  /// What stands before them.
  final Widget leading;

  /// Where the centre of [leading] is from the row's start.
  final double leadingCenter;

  /// Called on a tap; null takes none.
  final VoidCallback? onTap;

  /// The colour of the words; null for a row's.
  final Color? color;

  /// Quieter words after them.
  final Widget? detail;

  @override
  Widget build(BuildContext context) {
    final SoundPickerView(:style, :colors) = view;
    final spec = style.row;
    return ChromeInk(
      color: colors.press,
      hoverColor: colors.hover,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: spec.minHeight),
        child: Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: leadingCenter * 2,
              child: Center(child: leading),
            ),
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: spec.textStart,
                end: spec.textEnd,
                top: spec.verticalPadding,
                bottom: spec.verticalPadding,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      words,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ChromeTypography.of(context).copyWith(
                        fontSize: spec.textSize,
                        color: color ?? colors.text,
                      ),
                    ),
                  ),
                  ?detail,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
