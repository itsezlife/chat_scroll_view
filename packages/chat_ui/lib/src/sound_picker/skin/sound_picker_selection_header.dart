import 'package:chat_ui/src/sound_picker/skin/sound_picker_button.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The bar over a sound picker's list while tones are selected: how many, and
/// what can be done with them.
class SoundPickerSelectionHeader extends StatelessWidget {
  /// The bar of [view]; [onDelete] deletes what is selected.
  const SoundPickerSelectionHeader({
    required this.view,
    required this.onDelete,
    super.key,
  });

  /// What it is of.
  final SoundPickerView view;

  /// Deletes the selected tones.
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final SoundPickerView(:style, :colors, :actions) = view;
    final spec = style.header;
    final strings = ChromeStringsScope.soundPickerOf(context);
    Widget button(ChromeIconId icon, String label, VoidCallback onTap) =>
        SoundPickerButton(
          icon: icon,
          label: label,
          extent: spec.button,
          glyph: spec.glyph,
          color: colors.heading,
          press: colors.press,
          hover: colors.hover,
          onTap: onTap,
        );
    return SizedBox(
      height: spec.height,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: spec.buttonInset),
        child: Row(
          children: [
            button(ChromeIconId.close, strings.cancel, actions.clearSelection),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  strings.selected(actions.selected.length),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: ChromeTypography.of(context).copyWith(
                    fontSize: spec.titleSize,
                    fontWeight: spec.titleWeight,
                    color: colors.heading,
                  ),
                ),
              ),
            ),
            if (actions.canShare)
              button(ChromeIconId.share, strings.share, actions.shareSelected),
            button(ChromeIconId.delete, strings.delete, onDelete),
          ],
        ),
      ),
    );
  }
}
