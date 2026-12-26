import 'package:chat_ui/src/sound_picker/skin/sound_picker_colors.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_frames.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_sections.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// How a sound picker looks: what it stands on, what stands in it and in what
/// order, and every size and motion.
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | On | a page | a sheet | a box | a box, a sheet in a narrow window |
/// | The chosen row | a radio | a check | a radio | a radio |
/// | Deleting | hold, then the header | a swipe | a secondary click | — |
/// | It is asked first | yes | yes | no | — |
/// | Saving | leaving | the header | under the list | at once |
@immutable
final class SoundPickerStyle extends Equatable {
  /// A style of the given parts; what is left out is Android's.
  const SoundPickerStyle({
    required this.form,
    required this.sections,
    this.colors = SoundPickerColors.cards,
    this.surface = const SoundPickerSurfaceSpec(),
    this.header = const SoundPickerHeaderSpec(),
    this.card = const SoundPickerCardSpec(),
    this.title = const SoundPickerTitleSpec(),
    this.note = const SoundPickerNoteSpec(),
    this.row = const SoundPickerRowSpec(),
    this.mark = const SoundPickerMarkSpec.radio(),
    this.upload = const SoundPickerUploadSpec(),
    this.volume = const SoundPickerVolumeSpec(),
    this.delete = SoundPickerDelete.none,
    this.asksToDelete = true,
    this.swipe = const SoundPickerSwipeSpec(),
    this.footer,
  });

  /// The preset of [platform].
  static SoundPickerStyle of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop => desktop,
    SoundPlatform.web => web,
  };

  /// Android's.
  static const SoundPickerStyle android = SoundPickerStyle(
    form: SoundPickerFormSpec.always(SoundPickerForm.page),
    sections: [
      SoundPickerSectionSpec([
        SoundPickerRowKind.account,
        SoundPickerRowKind.upload,
      ], title: SoundPickerTitleKind.own),
      SoundPickerSectionSpec([
        SoundPickerRowKind.none,
        SoundPickerRowKind.standard,
        SoundPickerRowKind.builtIn,
        SoundPickerRowKind.system,
      ], title: SoundPickerTitleKind.system),
    ],
    card: SoundPickerCardSpec(inset: 12, radius: 16, gap: 12, bottomGap: 12),
    title: SoundPickerTitleSpec(minHeight: 40),
    delete: SoundPickerDelete.hold,
  );

  /// iOS's.
  static const SoundPickerStyle ios = SoundPickerStyle(
    form: SoundPickerFormSpec.always(SoundPickerForm.sheet),
    sections: [
      SoundPickerSectionSpec(
        [SoundPickerRowKind.account, SoundPickerRowKind.upload],
        title: SoundPickerTitleKind.own,
        note: SoundPickerNoteKind.hold,
      ),
      SoundPickerSectionSpec([
        SoundPickerRowKind.standard,
        SoundPickerRowKind.none,
        SoundPickerRowKind.builtIn,
      ], title: SoundPickerTitleKind.app),
      SoundPickerSectionSpec([
        SoundPickerRowKind.system,
      ], title: SoundPickerTitleKind.system),
    ],
    colors: SoundPickerColors.quietCards,
    surface: SoundPickerSurfaceSpec(
      sheetRadius: 38,
      fillsSheet: true,
      sheetOpening: ChromeSheetOpening.slide(
        open: Duration(milliseconds: 400),
        close: Duration(milliseconds: 300),
      ),
    ),
    header: SoundPickerHeaderSpec(
      height: 64,
      leading: ChromeIconId.close,
      button: 44,
      buttonInset: 12,
    ),
    card: SoundPickerCardSpec(
      inset: 16,
      radius: 26,
      topGap: 24,
      gap: 35,
      bottomGap: 24,
    ),
    title: SoundPickerTitleSpec(
      size: 13,
      weight: FontWeight.w400,
      padding: EdgeInsetsDirectional.fromSTEB(16, 0, 16, 7),
      isOnCard: false,
      isUpperCase: true,
    ),
    row: SoundPickerRowSpec(
      minHeight: 52,
      textSize: 17,
      textStart: 62,
      textEnd: 16,
      verticalPadding: 15,
      dividerStart: 62,
      dividerEnd: 16,
      appear: Duration(milliseconds: 400),
    ),
    mark: SoundPickerMarkSpec.check(),
    upload: SoundPickerUploadSpec(plate: 0, glyph: 24),
    delete: SoundPickerDelete.swipe,
  );

  /// The desktop's.
  static const SoundPickerStyle desktop = SoundPickerStyle(
    form: SoundPickerFormSpec.always(SoundPickerForm.box),
    sections: [
      SoundPickerSectionSpec([
        SoundPickerRowKind.standard,
        SoundPickerRowKind.none,
        SoundPickerRowKind.account,
        SoundPickerRowKind.builtIn,
        SoundPickerRowKind.system,
        SoundPickerRowKind.upload,
      ], title: SoundPickerTitleKind.choose),
      SoundPickerSectionSpec(
        [SoundPickerRowKind.volume],
        title: SoundPickerTitleKind.volume,
        note: SoundPickerNoteKind.click,
      ),
    ],
    colors: SoundPickerColors.plain,
    header: _boxHeader,
    title: SoundPickerTitleSpec(
      padding: EdgeInsetsDirectional.fromSTEB(22, 7, 10, 9),
    ),
    note: SoundPickerNoteSpec(
      size: 12,
      padding: EdgeInsetsDirectional.fromSTEB(22, 8, 22, 16),
      isBand: true,
    ),
    row: _boxRow,
    mark: _boxMark,
    upload: SoundPickerUploadSpec(center: 35),
    delete: SoundPickerDelete.menu,
    asksToDelete: false,
    footer: SoundPickerFooterSpec(),
  );

  /// The browser's.
  static const SoundPickerStyle web = SoundPickerStyle(
    form: SoundPickerFormSpec(
      compact: SoundPickerForm.sheet,
      wide: SoundPickerForm.box,
    ),
    sections: [
      SoundPickerSectionSpec([
        SoundPickerRowKind.standard,
        SoundPickerRowKind.none,
      ]),
    ],
    colors: SoundPickerColors.plain,
    header: _boxHeader,
    row: _boxRow,
    mark: _boxMark,
    footer: SoundPickerFooterSpec(),
  );

  static const SoundPickerHeaderSpec _boxHeader = SoundPickerHeaderSpec(
    height: 48,
    isCentered: false,
    titleSize: 16,
    subtitleSize: 13,
    leading: ChromeIconId.close,
    button: 40,
    glyph: 20,
  );

  static const SoundPickerRowSpec _boxRow = SoundPickerRowSpec(
    minHeight: 38,
    textSize: 14,
    textStart: 56,
    textEnd: 24,
    divider: 0,
  );

  static const SoundPickerMarkSpec _boxMark = SoundPickerMarkSpec.radio(
    size: 22,
    center: 35,
    inset: 2,
    fill: SoundRadioFill.growing,
    duration: Duration(milliseconds: 120),
    curve: Curves.linear,
  );

  /// What it stands on.
  final SoundPickerFormSpec form;

  /// What stands in it, from the top.
  final List<SoundPickerSectionSpec> sections;

  /// Its colours. A static function, so that two styles of one are equal.
  final SoundPickerPalette colors;

  /// The sheet or the box.
  final SoundPickerSurfaceSpec surface;

  /// The bar over the list.
  final SoundPickerHeaderSpec header;

  /// The cards the rows stand on.
  final SoundPickerCardSpec card;

  /// The words over a section.
  final SoundPickerTitleSpec title;

  /// The words under a section.
  final SoundPickerNoteSpec note;

  /// A row.
  final SoundPickerRowSpec row;

  /// What tells the chosen row.
  final SoundPickerMarkSpec mark;

  /// The row that adds a tone.
  final SoundPickerUploadSpec upload;

  /// The volume's line.
  final SoundPickerVolumeSpec volume;

  /// How a tone is deleted.
  final SoundPickerDelete delete;

  /// Whether the user is asked before it is.
  final bool asksToDelete;

  /// The action a row is pulled aside from, with [SoundPickerDelete.swipe].
  final SoundPickerSwipeSpec swipe;

  /// The buttons under the list; null has them in the header.
  final SoundPickerFooterSpec? footer;

  /// This style with the given parts replaced; [footer] is given as a
  /// function, so that none can be told from one left alone.
  SoundPickerStyle copyWith({
    SoundPickerFormSpec? form,
    List<SoundPickerSectionSpec>? sections,
    SoundPickerPalette? colors,
    SoundPickerSurfaceSpec? surface,
    SoundPickerHeaderSpec? header,
    SoundPickerCardSpec? card,
    SoundPickerTitleSpec? title,
    SoundPickerNoteSpec? note,
    SoundPickerRowSpec? row,
    SoundPickerMarkSpec? mark,
    SoundPickerUploadSpec? upload,
    SoundPickerVolumeSpec? volume,
    SoundPickerDelete? delete,
    bool? asksToDelete,
    SoundPickerSwipeSpec? swipe,
    SoundPickerFooterSpec? Function()? footer,
  }) => SoundPickerStyle(
    form: form ?? this.form,
    sections: sections ?? this.sections,
    colors: colors ?? this.colors,
    surface: surface ?? this.surface,
    header: header ?? this.header,
    card: card ?? this.card,
    title: title ?? this.title,
    note: note ?? this.note,
    row: row ?? this.row,
    mark: mark ?? this.mark,
    upload: upload ?? this.upload,
    volume: volume ?? this.volume,
    delete: delete ?? this.delete,
    asksToDelete: asksToDelete ?? this.asksToDelete,
    swipe: swipe ?? this.swipe,
    footer: footer == null ? this.footer : footer(),
  );

  @override
  List<Object?> get props => [
    form,
    sections,
    colors,
    surface,
    header,
    card,
    title,
    note,
    row,
    mark,
    upload,
    volume,
    delete,
    asksToDelete,
    swipe,
    footer,
  ];
}
