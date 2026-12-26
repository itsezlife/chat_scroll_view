import 'package:chat_ui/src/sound_picker/skin/sound_picker_colors.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_sections.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_specs.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_style.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_actions.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_controller.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_state.dart';
import 'package:flutter/widgets.dart';

/// What a part of a sound picker is built from.
@immutable
final class SoundPickerView {
  /// [picker] on a [form] in [style].
  const SoundPickerView({
    required this.picker,
    required this.actions,
    required this.state,
    required this.style,
    required this.colors,
    required this.form,
    required this.leave,
  });

  /// Takes what the user chooses.
  final SoundPickerController picker;

  /// Takes what else they do.
  final SoundPickerActions actions;

  /// What it shows now.
  final SoundPickerState state;

  /// How it looks.
  final SoundPickerStyle style;

  /// Its colours in the theme it stands in.
  final SoundPickerColors colors;

  /// What it stands on.
  final SoundPickerForm form;

  /// Leaves the picker; with `isSaved` the choice is confirmed first.
  final void Function({required bool isSaved}) leave;
}

/// Draws a part in place of [stock], which may be used in it.
typedef SoundPickerPartBuilder =
    Widget Function(BuildContext context, SoundPickerView view, Widget stock);

/// Draws [row] in place of [stock].
typedef SoundPickerRowBuilder =
    Widget Function(
      BuildContext context,
      SoundPickerView view,
      SoundPickerRow row,
      Widget stock,
    );

/// Draws the words over or under [section] in place of [stock].
typedef SoundPickerWordsBuilder =
    Widget Function(
      BuildContext context,
      SoundPickerView view,
      SoundPickerSection section,
      Widget stock,
    );

/// The parts of a sound picker a host draws itself; null keeps the stock one.
@immutable
final class SoundPickerSlots {
  /// Slots for the given parts.
  const SoundPickerSlots({
    this.header,
    this.selectionHeader,
    this.picture,
    this.title,
    this.note,
    this.row,
    this.mark,
    this.footer,
  });

  /// The bar over the list.
  final SoundPickerPartBuilder? header;

  /// The bar while tones are selected.
  final SoundPickerPartBuilder? selectionHeader;

  /// The picture at the end of the bar, of whose sound this is; null for none.
  final WidgetBuilder? picture;

  /// The words over a section.
  final SoundPickerWordsBuilder? title;

  /// The words under a section.
  final SoundPickerWordsBuilder? note;

  /// A row, the one of the volume included.
  final SoundPickerRowBuilder? row;

  /// What tells whether a row is chosen, or selected.
  final SoundPickerRowBuilder? mark;

  /// The buttons under the list.
  final SoundPickerPartBuilder? footer;
}
