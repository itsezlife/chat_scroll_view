import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_specs.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_policy.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The buttons under a sound picker's list: save and cancel, or close where a
/// choice is saved by itself.
class SoundPickerFooter extends StatelessWidget {
  /// The buttons of [view], by [spec].
  const SoundPickerFooter({required this.view, required this.spec, super.key});

  /// What they are of.
  final SoundPickerView view;

  /// Their sizes.
  final SoundPickerFooterSpec spec;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.soundPickerOf(context);
    final confirms = view.picker.policy.saves == SoundPickerSaves.onConfirm;
    return Padding(
      padding: spec.padding,
      child: OverflowBar(
        alignment: MainAxisAlignment.end,
        overflowAlignment: OverflowBarAlignment.end,
        spacing: spec.gap,
        children: [
          _button(
            context,
            confirms ? strings.cancel : strings.close,
            isSaved: false,
          ),
          if (confirms) _button(context, strings.save, isSaved: true),
        ],
      ),
    );
  }

  Widget _button(BuildContext context, String label, {required bool isSaved}) =>
      Semantics(
        button: true,
        container: true,
        child: ChromeInk(
          color: view.colors.press,
          hoverColor: view.colors.hover,
          borderRadius: BorderRadius.circular(spec.radius),
          onTap: () => view.leave(isSaved: isSaved),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: spec.height),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: spec.textInset),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  label,
                  style: ChromeTypography.of(context).copyWith(
                    fontSize: spec.textSize,
                    fontWeight: FontWeight.w600,
                    color: view.colors.accent,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
