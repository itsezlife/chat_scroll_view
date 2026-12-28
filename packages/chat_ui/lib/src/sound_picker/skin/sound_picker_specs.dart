import 'package:chat_ui/src/sound_picker/skin/sound_picker_frames.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

/// What a sound picker stands on.
enum SoundPickerForm {
  /// A page of its own.
  page,

  /// A sheet from the bottom.
  sheet,

  /// A box in the middle.
  box,
}

/// Which [SoundPickerForm] a window gets.
@immutable
final class SoundPickerFormSpec extends Equatable {
  /// [compact] in a narrow window, else [wide].
  const SoundPickerFormSpec({required this.compact, required this.wide});

  /// The same in every window.
  const SoundPickerFormSpec.always(SoundPickerForm form)
    : compact = form,
      wide = form;

  /// In a window as narrow as a phone.
  final SoundPickerForm compact;

  /// In a wider one.
  final SoundPickerForm wide;

  /// The form in a window of [width].
  SoundPickerForm of(ChromeWidthClass width) =>
      width.isCompact ? compact : wide;

  @override
  List<Object?> get props => [compact, wide];
}

/// How the user deletes a tone of their own. A screen reader has the action on
/// the row in every way but [none].
enum SoundPickerDelete {
  /// Not here.
  none,

  /// Holding a row selects it; the header then has the actions.
  hold,

  /// The row is pulled aside from the action.
  swipe,

  /// A secondary click opens a menu.
  menu,
}

/// The sheet or the box: how large and how it opens. A page takes the host's
/// route.
@immutable
final class SoundPickerSurfaceSpec extends Equatable {
  /// A surface of these sizes.
  const SoundPickerSurfaceSpec({
    this.sheetRadius = 12,
    this.fillsSheet = false,
    this.sheetMaxWidth = 640,
    this.sheetOpening = const ChromeSheetOpening.slide(
      open: Duration(milliseconds: 300),
      close: Duration(milliseconds: 200),
    ),
    this.boxWidth = 364,
    this.boxMaxHeight = 640,
    this.listMaxHeight = 492,
    this.boxOpening = const Duration(milliseconds: 200),
  });

  /// The round of the sheet's top corners.
  final double sheetRadius;

  /// Whether the sheet is as tall as it can be, however short the list.
  final bool fillsSheet;

  /// The widest the sheet grows.
  final double sheetMaxWidth;

  /// The sheet's motion.
  final ChromeSheetOpening sheetOpening;

  /// The box's width.
  final double boxWidth;

  /// The tallest the box grows.
  final double boxMaxHeight;

  /// The tallest the list in the box grows.
  final double listMaxHeight;

  /// How long the box takes to come and go.
  final Duration boxOpening;

  @override
  List<Object?> get props => [
    sheetRadius,
    fillsSheet,
    sheetMaxWidth,
    sheetOpening,
    boxWidth,
    boxMaxHeight,
    listMaxHeight,
    boxOpening,
  ];
}

/// The bar over the list.
@immutable
final class SoundPickerHeaderSpec extends Equatable {
  /// A bar of these sizes.
  const SoundPickerHeaderSpec({
    this.height = 56,
    this.isCentered = true,
    this.titleSize = 17,
    this.titleWeight = FontWeight.w600,
    this.subtitleSize = 14,
    this.titleInset = 24,
    this.leading = ChromeIconId.back,
    this.button = 48,
    this.glyph = 24,
    this.buttonInset = 4,
    this.picture = 42,
    this.pictureInset = 8,
    this.swap = const Duration(milliseconds: 200),
  });

  /// Its height, without what the system covers.
  final double height;

  /// Whether the title stands in the middle; otherwise at the start.
  final bool isCentered;

  /// The title's size.
  final double titleSize;

  /// Its weight.
  final FontWeight titleWeight;

  /// The size of the words under it.
  final double subtitleSize;

  /// Before a title with no button beside it.
  final double titleInset;

  /// What leaves, where nothing under the list does.
  final ChromeIconId leading;

  /// The side of a button.
  final double button;

  /// The glyph in it.
  final double glyph;

  /// Between a button and the edge.
  final double buttonInset;

  /// The side of the host's picture.
  final double picture;

  /// Between it and the end.
  final double pictureInset;

  /// How long the bar takes to give way to the one of a selection.
  final Duration swap;

  @override
  List<Object?> get props => [
    height,
    isCentered,
    titleSize,
    titleWeight,
    subtitleSize,
    titleInset,
    leading,
    button,
    glyph,
    buttonInset,
    picture,
    pictureInset,
    swap,
  ];
}

/// The cards the rows stand on, and the room between them.
@immutable
final class SoundPickerCardSpec extends Equatable {
  /// Cards of these sizes.
  const SoundPickerCardSpec({
    this.inset = 0,
    this.radius = 0,
    this.topGap = 0,
    this.gap = 0,
    this.bottomGap = 0,
  });

  /// Between a card and the edges of the surface.
  final double inset;

  /// The round of its corners.
  final double radius;

  /// Over the first section.
  final double topGap;

  /// Between two sections.
  final double gap;

  /// Under the last one.
  final double bottomGap;

  @override
  List<Object?> get props => [inset, radius, topGap, gap, bottomGap];
}

/// The words over a section.
@immutable
final class SoundPickerTitleSpec extends Equatable {
  /// Words of these sizes.
  const SoundPickerTitleSpec({
    this.size = 14,
    this.weight = FontWeight.w600,
    this.padding = const EdgeInsetsDirectional.fromSTEB(20, 7, 20, 0),
    this.minHeight = 0,
    this.isOnCard = true,
    this.isUpperCase = false,
  });

  /// Their size.
  final double size;

  /// Their weight.
  final FontWeight weight;

  /// Around them.
  final EdgeInsetsDirectional padding;

  /// The least height, [padding] included.
  final double minHeight;

  /// Whether they stand on the card; otherwise over it.
  final bool isOnCard;

  /// Whether they are all capitals.
  final bool isUpperCase;

  @override
  List<Object?> get props => [
    size,
    weight,
    padding,
    minHeight,
    isOnCard,
    isUpperCase,
  ];
}

/// The words under a section.
@immutable
final class SoundPickerNoteSpec extends Equatable {
  /// Words of these sizes.
  const SoundPickerNoteSpec({
    this.size = 13,
    this.padding = const EdgeInsetsDirectional.fromSTEB(16, 7, 16, 7),
    this.isBand = false,
  });

  /// Their size.
  final double size;

  /// Around them.
  final EdgeInsetsDirectional padding;

  /// Whether they stand on a band from edge to edge.
  final bool isBand;

  @override
  List<Object?> get props => [size, padding, isBand];
}

/// A row with a mark and words.
@immutable
final class SoundPickerRowSpec extends Equatable {
  /// A row of these sizes.
  const SoundPickerRowSpec({
    this.minHeight = 50,
    this.textSize = 16,
    this.textStart = 61,
    this.textEnd = 23,
    this.verticalPadding = 8,
    this.divider = 0.5,
    this.dividerStart = 60,
    this.dividerEnd = 0,
    this.appear = const Duration(milliseconds: 200),
  });

  /// Its least height.
  final double minHeight;

  /// The size of its words.
  final double textSize;

  /// Where they start.
  final double textStart;

  /// The room after them.
  final double textEnd;

  /// Over and under them, for words larger than the row.
  final double verticalPadding;

  /// The height of the hairline to the next row; 0 for none.
  final double divider;

  /// Where it starts.
  final double dividerStart;

  /// The room after it.
  final double dividerEnd;

  /// How long a tone that is added takes to show.
  final Duration appear;

  @override
  List<Object?> get props => [
    minHeight,
    textSize,
    textStart,
    textEnd,
    verticalPadding,
    divider,
    dividerStart,
    dividerEnd,
    appear,
  ];
}

/// What tells the chosen row.
@immutable
sealed class SoundPickerMarkSpec extends Equatable {
  const SoundPickerMarkSpec();

  /// A ring in every row, with a dot in the chosen one.
  const factory SoundPickerMarkSpec.radio({
    double size,
    double center,
    double stroke,
    double inset,
    double dot,
    SoundRadioFill fill,
    Duration duration,
    Curve curve,
  }) = SoundPickerMarkSpec$Radio;

  /// A check in the chosen row alone.
  const factory SoundPickerMarkSpec.check({double size, double center}) =
      SoundPickerMarkSpec$Check;

  /// How large it is.
  double get size;

  /// Where its centre is from the row's start.
  double get center;
}

/// See [SoundPickerMarkSpec.radio].
final class SoundPickerMarkSpec$Radio extends SoundPickerMarkSpec {
  /// A ring in every row.
  const SoundPickerMarkSpec$Radio({
    this.size = 20,
    this.center = 31,
    this.stroke = 2,
    this.inset = 1,
    this.dot = 10,
    this.fill = SoundRadioFill.closing,
    this.duration = const Duration(milliseconds: 200),
    this.curve = Curves.easeInOut,
  });

  @override
  final double size;

  @override
  final double center;

  /// The ring's stroke.
  final double stroke;

  /// How far inside [size] the stroke is centred.
  final double inset;

  /// The dot, across.
  final double dot;

  /// How it becomes chosen.
  final SoundRadioFill fill;

  /// How long that takes.
  final Duration duration;

  /// Its curve.
  final Curve curve;

  @override
  List<Object?> get props => [
    size,
    center,
    stroke,
    inset,
    dot,
    fill,
    duration,
    curve,
  ];
}

/// See [SoundPickerMarkSpec.check].
final class SoundPickerMarkSpec$Check extends SoundPickerMarkSpec {
  /// A check in the chosen row alone.
  const SoundPickerMarkSpec$Check({this.size = 18, this.center = 31});

  @override
  final double size;

  @override
  final double center;

  @override
  List<Object?> get props => [size, center];
}

/// The glyph of the row that adds a tone. Its words are a row's.
@immutable
final class SoundPickerUploadSpec extends Equatable {
  /// A glyph of these sizes.
  const SoundPickerUploadSpec({
    this.center = 31,
    this.plate = 22,
    this.glyph = 16,
  });

  /// Where its centre is from the row's start.
  final double center;

  /// The round plate behind it, across; 0 for none.
  final double plate;

  /// The glyph.
  final double glyph;

  @override
  List<Object?> get props => [center, plate, glyph];
}

/// The volume's line.
@immutable
final class SoundPickerVolumeSpec extends Equatable {
  /// A line of these sizes.
  const SoundPickerVolumeSpec({
    this.padding = const EdgeInsetsDirectional.fromSTEB(21, 7, 21, 4),
    this.line = 3,
    this.knob = 15,
    this.height = 24,
    this.labelSize = 14,
    this.labelWidth = 44,
    this.fold = const Duration(milliseconds: 150),
    this.step = 0.05,
  });

  /// Around it.
  final EdgeInsetsDirectional padding;

  /// How thick it is.
  final double line;

  /// The knob, across.
  final double knob;

  /// How tall the part that takes a press is.
  final double height;

  /// The size of the number after it.
  final double labelSize;

  /// The room for that number.
  final double labelWidth;

  /// How long the section takes to go where nothing sounds, and to come.
  final Duration fold;

  /// How much a screen reader's step changes.
  final double step;

  @override
  List<Object?> get props => [
    padding,
    line,
    knob,
    height,
    labelSize,
    labelWidth,
    fold,
    step,
  ];
}

/// The action a row is pulled aside from.
@immutable
final class SoundPickerSwipeSpec extends Equatable {
  /// An action of these sizes.
  const SoundPickerSwipeSpec({
    this.pill = const Size(60, 32),
    this.textSize = 13,
    this.textInset = 8,
    this.edge = 10,
    this.flingFrom = 100,
    this.fullAfter = 100,
    this.settle = const Duration(milliseconds: 600),
  });

  /// The pill, at its smallest.
  final Size pill;

  /// The size of its word.
  final double textSize;

  /// The least room either side of the word.
  final double textInset;

  /// Between the pill and both sides of what is bared.
  final double edge;

  /// A release faster than this goes the way of the finger.
  final double flingFrom;

  /// Pulled this much past its place, a row let go runs the action; null for
  /// never.
  final double? fullAfter;

  /// How long the row takes to its place.
  final Duration settle;

  @override
  List<Object?> get props => [
    pill,
    textSize,
    textInset,
    edge,
    flingFrom,
    fullAfter,
    settle,
  ];
}

/// The buttons under the list.
@immutable
final class SoundPickerFooterSpec extends Equatable {
  /// Buttons of these sizes.
  const SoundPickerFooterSpec({
    this.height = 34,
    this.textSize = 14,
    this.padding = const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 10),
    this.gap = 8,
    this.textInset = 12,
    this.radius = 6,
  });

  /// A button's height.
  final double height;

  /// The size of its words.
  final double textSize;

  /// Around them all.
  final EdgeInsetsDirectional padding;

  /// Between two.
  final double gap;

  /// Either side of the words.
  final double textInset;

  /// The round of a press.
  final double radius;

  @override
  List<Object?> get props => [
    height,
    textSize,
    padding,
    gap,
    textInset,
    radius,
  ];
}
