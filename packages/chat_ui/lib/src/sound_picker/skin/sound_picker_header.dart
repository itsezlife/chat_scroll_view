import 'package:chat_ui/src/sound_picker/skin/sound_picker_button.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_policy.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The bar over a sound picker's list: its title, and the buttons that leave
/// it where none stand under the list.
class SoundPickerHeader extends StatelessWidget {
  /// The bar of [view] with [title].
  const SoundPickerHeader({
    required this.view,
    required this.title,
    this.subtitle,
    this.picture,
    super.key,
  });

  /// What it is of.
  final SoundPickerView view;

  /// Its words.
  final String title;

  /// The words under them.
  final String? subtitle;

  /// The host's picture at its end.
  final WidgetBuilder? picture;

  @override
  Widget build(BuildContext context) {
    final SoundPickerView(:style, :colors, :picker) = view;
    final spec = style.header;
    final strings = ChromeStringsScope.soundPickerOf(context);
    final face = ChromeTypography.of(context);
    final leaves = style.footer == null;
    final confirms =
        leaves && picker.policy.saves == SoundPickerSaves.onConfirm;
    final start = leaves ? spec.buttonInset + spec.button : 0.0;
    final end = confirms
        ? spec.buttonInset + spec.button
        : picture != null
        ? spec.pictureInset + spec.picture
        : 0.0;
    final side = spec.isCentered && start < end ? end : start;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: spec.isCentered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: face.copyWith(
              fontSize: spec.titleSize,
              fontWeight: spec.titleWeight,
              color: colors.heading,
            ),
          ),
        ),
        if (subtitle case final subtitle?)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: face.copyWith(
              fontSize: spec.subtitleSize,
              color: colors.second,
            ),
          ),
      ],
    );
    return SizedBox(
      height: spec.height,
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: side == 0 ? spec.titleInset : side + 8,
                end: (spec.isCentered ? side : end) + 8,
              ),
              child: Align(
                alignment: spec.isCentered
                    ? Alignment.center
                    : AlignmentDirectional.centerStart,
                child: words,
              ),
            ),
          ),
          if (leaves)
            PositionedDirectional(
              start: spec.buttonInset,
              top: 0,
              bottom: 0,
              child: Center(
                child: _button(
                  icon: spec.leading,
                  label: spec.leading == ChromeIconId.back
                      ? strings.back
                      : strings.close,
                  onTap: () => view.leave(isSaved: false),
                ),
              ),
            ),
          if (confirms)
            PositionedDirectional(
              end: spec.buttonInset,
              top: 0,
              bottom: 0,
              child: Center(
                child: _button(
                  icon: ChromeIconId.confirm,
                  label: strings.save,
                  color: colors.accent,
                  onTap: () => view.leave(isSaved: true),
                ),
              ),
            )
          else if (picture case final picture?)
            PositionedDirectional(
              end: spec.pictureInset,
              top: 0,
              bottom: 0,
              child: Center(
                child: SizedBox.square(
                  dimension: spec.picture,
                  child: Builder(builder: picture),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _button({
    required ChromeIconId icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    final SoundPickerView(:style, :colors) = view;
    return SoundPickerButton(
      icon: icon,
      label: label,
      extent: style.header.button,
      glyph: style.header.glyph,
      color: color ?? colors.heading,
      press: colors.press,
      hover: colors.hover,
      onTap: onTap,
    );
  }
}
