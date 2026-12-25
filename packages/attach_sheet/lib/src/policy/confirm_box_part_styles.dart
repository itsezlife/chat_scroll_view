import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The title of a confirm box and the button at its end that opens the options.
@immutable
final class ConfirmBoxHeaderStyle {
  /// Every value given.
  const ConfirmBoxHeaderStyle({
    required this.height,
    required this.padding,
    required this.title,
    required this.button,
    required this.buttonInk,
    required this.iconSize,
  });

  /// A title of 16 at 28 and 13 in a zone of 56, a button of 48 by 54.
  static const ConfirmBoxHeaderStyle $Desktop = ConfirmBoxHeaderStyle(
    height: 56,
    padding: EdgeInsetsDirectional.only(start: 28, top: 13, end: 52),
    title: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    button: Size(48, 54),
    buttonInk: 21,
    iconSize: 20,
  );

  /// A title of 17, a button of 40.
  static const ConfirmBoxHeaderStyle $Web = ConfirmBoxHeaderStyle(
    height: 48,
    padding: EdgeInsetsDirectional.fromSTEB(20, 16, 48, 8),
    title: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
    button: Size(48, 56),
    buttonInk: 20,
    iconSize: 24,
  );

  /// The least height of the zone; the previews start under it.
  final double height;

  /// The space around the title.
  final EdgeInsetsDirectional padding;

  /// The title, in the colour of `ConfirmBoxColors.title`.
  final TextStyle title;

  /// The options button at the top end.
  final Size button;

  /// The radius of its press.
  final double buttonInk;

  /// The size of its glyph.
  final double iconSize;

  /// This with some values changed.
  ConfirmBoxHeaderStyle copyWith({
    double? height,
    EdgeInsetsDirectional? padding,
    TextStyle? title,
    Size? button,
    double? buttonInk,
    double? iconSize,
  }) => ConfirmBoxHeaderStyle(
    height: height ?? this.height,
    padding: padding ?? this.padding,
    title: title ?? this.title,
    button: button ?? this.button,
    buttonInk: buttonInk ?? this.buttonInk,
    iconSize: iconSize ?? this.iconSize,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxHeaderStyle &&
      other.height == height &&
      other.padding == padding &&
      other.title == title &&
      other.button == button &&
      other.buttonInk == buttonInk &&
      other.iconSize == iconSize;

  @override
  int get hashCode =>
      Object.hash(height, padding, title, button, buttonInk, iconSize);
}

/// A photo or a video that goes on its own.
@immutable
final class ConfirmBoxSingleStyle {
  /// Every value given.
  const ConfirmBoxSingleStyle({
    required this.widthShare,
    required this.maxHeight,
    required this.minWidth,
    required this.minHeight,
    required this.keepsRatio,
    required this.radius,
  });

  /// Its own ratio, at most 245 tall.
  static const ConfirmBoxSingleStyle $Desktop = ConfirmBoxSingleStyle(
    widthShare: 1.5,
    maxHeight: 245,
    minWidth: 20,
    minHeight: 36,
    keepsRatio: true,
    radius: 6,
  );

  /// Cut to 384 by 320.
  static const ConfirmBoxSingleStyle $Web = ConfirmBoxSingleStyle(
    widthShare: 320 / 384,
    maxHeight: 320,
    minWidth: 0,
    minHeight: 0,
    keepsRatio: false,
    radius: 0,
  );

  /// The size of a picture of [picture] pixels in a place [width] wide; null
  /// for one not read yet, which gets the tallest place. One smaller than the
  /// place is as large as it is; with [fills], for what moves, it grows until
  /// it reaches [width] or [maxHeight].
  Size fit(Size? picture, double width, {bool fills = false}) {
    if (!keepsRatio || picture == null || picture.isEmpty) {
      return Size(width, math.min(widthShare * width, maxHeight));
    }
    final growth = fills
        ? math.max(
            1,
            math.min(width / picture.width, maxHeight / picture.height),
          )
        : 1;
    final shown = math.max(math.min(picture.width * growth, width), minWidth);
    final height = picture.height * shown / picture.width;
    final tallest = math.min(widthShare * shown, maxHeight);
    if (height <= tallest) return Size(shown, height);
    return Size(math.max(shown * tallest / height, minWidth), tallest);
  }

  /// The tallest it is, as a share of its width.
  final double widthShare;

  /// And at most this.
  final double maxHeight;

  /// The narrowest the picture is.
  final double minWidth;

  /// The least height of its place.
  final double minHeight;

  /// Whether it is shown whole, in its own ratio, over side strips; else it fills the tallest place and is cut.
  final bool keepsRatio;

  /// The corners of its place.
  final double radius;

  /// This with some values changed.
  ConfirmBoxSingleStyle copyWith({
    double? widthShare,
    double? maxHeight,
    double? minWidth,
    double? minHeight,
    bool? keepsRatio,
    double? radius,
  }) => ConfirmBoxSingleStyle(
    widthShare: widthShare ?? this.widthShare,
    maxHeight: maxHeight ?? this.maxHeight,
    minWidth: minWidth ?? this.minWidth,
    minHeight: minHeight ?? this.minHeight,
    keepsRatio: keepsRatio ?? this.keepsRatio,
    radius: radius ?? this.radius,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxSingleStyle &&
      other.widthShare == widthShare &&
      other.maxHeight == maxHeight &&
      other.minWidth == minWidth &&
      other.minHeight == minHeight &&
      other.keepsRatio == keepsRatio &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(
    widthShare,
    maxHeight,
    minWidth,
    minHeight,
    keepsRatio,
    radius,
  );
}

/// Where the parts of a file row are.
@immutable
final class ConfirmBoxRowLayout {
  /// Every value given.
  const ConfirmBoxRowLayout({
    required this.height,
    required this.leading,
    required this.radius,
    required this.gap,
    required this.nameTop,
    required this.statusTop,
  });

  /// The height of the row, without a caption.
  final double height;

  /// The side of the picture or the disc at the start.
  final double leading;

  /// Its corners; half of [leading] for a disc.
  final double radius;

  /// The space between it and the words.
  final double gap;

  /// The top of the name; null to centre it, with the size, in the row.
  final double? nameTop;

  /// The top of the size.
  final double statusTop;

  /// This with some values changed.
  ConfirmBoxRowLayout copyWith({
    double? height,
    double? leading,
    double? radius,
    double? gap,
    ValueGetter<double?>? nameTop,
    double? statusTop,
  }) => ConfirmBoxRowLayout(
    height: height ?? this.height,
    leading: leading ?? this.leading,
    radius: radius ?? this.radius,
    gap: gap ?? this.gap,
    nameTop: nameTop == null ? this.nameTop : nameTop(),
    statusTop: statusTop ?? this.statusTop,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxRowLayout &&
      other.height == height &&
      other.leading == leading &&
      other.radius == radius &&
      other.gap == gap &&
      other.nameTop == nameTop &&
      other.statusTop == statusTop;

  @override
  int get hashCode =>
      Object.hash(height, leading, radius, gap, nameTop, statusTop);
}

/// The two buttons at the end of a file row: its menu and delete.
@immutable
final class ConfirmBoxRowButtonsStyle {
  /// Every value given.
  const ConfirmBoxRowButtonsStyle({
    required this.extent,
    required this.top,
    required this.iconSize,
    required this.gap,
  });

  /// Two of 32, 2 from the top.
  static const ConfirmBoxRowButtonsStyle $Desktop = ConfirmBoxRowButtonsStyle(
    extent: 32,
    top: 2,
    iconSize: 18,
    gap: 8,
  );

  /// The side of each.
  final double extent;

  /// Their top in the row.
  final double top;

  /// The size of their glyphs.
  final double iconSize;

  /// The space between the words and the first.
  final double gap;

  /// This with some values changed.
  ConfirmBoxRowButtonsStyle copyWith({
    double? extent,
    double? top,
    double? iconSize,
    double? gap,
  }) => ConfirmBoxRowButtonsStyle(
    extent: extent ?? this.extent,
    top: top ?? this.top,
    iconSize: iconSize ?? this.iconSize,
    gap: gap ?? this.gap,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxRowButtonsStyle &&
      other.extent == extent &&
      other.top == top &&
      other.iconSize == iconSize &&
      other.gap == gap;

  @override
  int get hashCode => Object.hash(extent, top, iconSize, gap);
}

/// A row of a file or an audio.
@immutable
final class ConfirmBoxRowStyle {
  /// Every value given.
  const ConfirmBoxRowStyle({
    required this.picture,
    required this.icon,
    required this.iconOnAccent,
    required this.iconSize,
    required this.name,
    required this.status,
    required this.caption,
    required this.captionGap,
    required this.captionLine,
    required this.buttons,
  });

  /// A picture of 64 or a disc of 44, 13 semibold over 13.
  static const ConfirmBoxRowStyle $Desktop = ConfirmBoxRowStyle(
    picture: ConfirmBoxRowLayout(
      height: 64,
      leading: 64,
      radius: 3,
      gap: 10,
      nameTop: 7,
      statusTop: 37,
    ),
    icon: ConfirmBoxRowLayout(
      height: 44,
      leading: 44,
      radius: 22,
      gap: 11,
      nameTop: 6,
      statusTop: 27,
    ),
    iconOnAccent: true,
    iconSize: 22,
    name: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    status: TextStyle(fontSize: 13),
    caption: TextStyle(fontSize: 13),
    captionGap: 6,
    captionLine: 1.25,
    buttons: ConfirmBoxRowButtonsStyle.$Desktop,
  );

  /// A square of 48 and a name of 15.
  static const ConfirmBoxRowStyle $Web = ConfirmBoxRowStyle(
    picture: _web,
    icon: _web,
    iconOnAccent: false,
    iconSize: 24,
    name: TextStyle(fontSize: 15),
    status: null,
    caption: TextStyle(fontSize: 13),
    captionGap: 6,
    captionLine: 1.25,
    buttons: null,
  );

  static const ConfirmBoxRowLayout _web = ConfirmBoxRowLayout(
    height: 56,
    leading: 48,
    radius: 6,
    gap: 12,
    nameTop: null,
    statusTop: 0,
  );

  /// The row of a file with a picture.
  final ConfirmBoxRowLayout picture;

  /// The row of any other.
  final ConfirmBoxRowLayout icon;

  /// Whether the glyph of a file without a picture is on a disc in the accent,
  /// else on the dim surface.
  final bool iconOnAccent;

  /// The size of that glyph.
  final double iconSize;

  /// The name, cut in its middle where it is too long.
  final TextStyle name;

  /// The size of the file; null to leave it out.
  final TextStyle? status;

  /// The first line of its own caption, under the row.
  final TextStyle caption;

  /// The space above that line.
  final double captionGap;

  /// The height of that line, as a multiple of its font size.
  final double captionLine;

  /// Its buttons; null for the pill of the pictures.
  final ConfirmBoxRowButtonsStyle? buttons;

  /// This with some values changed.
  ConfirmBoxRowStyle copyWith({
    ConfirmBoxRowLayout? picture,
    ConfirmBoxRowLayout? icon,
    bool? iconOnAccent,
    double? iconSize,
    TextStyle? name,
    ValueGetter<TextStyle?>? status,
    TextStyle? caption,
    double? captionGap,
    double? captionLine,
    ValueGetter<ConfirmBoxRowButtonsStyle?>? buttons,
  }) => ConfirmBoxRowStyle(
    picture: picture ?? this.picture,
    icon: icon ?? this.icon,
    iconOnAccent: iconOnAccent ?? this.iconOnAccent,
    iconSize: iconSize ?? this.iconSize,
    name: name ?? this.name,
    status: status == null ? this.status : status(),
    caption: caption ?? this.caption,
    captionGap: captionGap ?? this.captionGap,
    captionLine: captionLine ?? this.captionLine,
    buttons: buttons == null ? this.buttons : buttons(),
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxRowStyle &&
      other.picture == picture &&
      other.icon == icon &&
      other.iconOnAccent == iconOnAccent &&
      other.iconSize == iconSize &&
      other.name == name &&
      other.status == status &&
      other.caption == caption &&
      other.captionGap == captionGap &&
      other.captionLine == captionLine &&
      other.buttons == buttons;

  @override
  int get hashCode => Object.hash(
    picture,
    icon,
    iconOnAccent,
    iconSize,
    name,
    status,
    caption,
    captionGap,
    captionLine,
    buttons,
  );
}

/// The pill of buttons over a picture.
@immutable
final class ConfirmBoxPillStyle {
  /// Every value given.
  const ConfirmBoxPillStyle({
    required this.button,
    required this.height,
    required this.standingButton,
    required this.standingWidth,
    required this.inset,
    required this.iconSize,
    required this.touch,
  });

  /// 24 by 26 a button, 5 from the corner; 25 by 30 standing.
  static const ConfirmBoxPillStyle $Desktop = ConfirmBoxPillStyle(
    button: 24,
    height: 26,
    standingButton: 25,
    standingWidth: 30,
    inset: 5,
    iconSize: 16,
    touch: 44,
  );

  /// How a pill of [buttons] lies on a picture of [size]; null for none, on one
  /// too small for it.
  Axis? axisFor(Size size, {required int buttons}) {
    if (button * buttons <= size.width && height <= size.height) {
      return Axis.horizontal;
    }
    return standingWidth <= size.width &&
            standingButton * buttons <= size.height
        ? Axis.vertical
        : null;
  }

  /// [inset], or less on a picture without the room for it.
  double insetFor(Size size, {required Axis axis}) {
    final thick = axis == Axis.horizontal
        ? size.height - height
        : size.width - standingWidth;
    return math.max(0, math.min(inset, thick / 2));
  }

  /// The length each button takes.
  final double button;

  /// How thick it lies.
  final double height;

  /// The length each takes in a pill that stands, on a picture too narrow for a
  /// lying one.
  final double standingButton;

  /// How thick it stands.
  final double standingWidth;

  /// The space to the corner of the picture.
  final double inset;

  /// The size of the glyphs.
  final double iconSize;

  /// The side a finger gets, where the picture has the room.
  final double touch;

  /// This with some values changed.
  ConfirmBoxPillStyle copyWith({
    double? button,
    double? height,
    double? standingButton,
    double? standingWidth,
    double? inset,
    double? iconSize,
    double? touch,
  }) => ConfirmBoxPillStyle(
    button: button ?? this.button,
    height: height ?? this.height,
    standingButton: standingButton ?? this.standingButton,
    standingWidth: standingWidth ?? this.standingWidth,
    inset: inset ?? this.inset,
    iconSize: iconSize ?? this.iconSize,
    touch: touch ?? this.touch,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxPillStyle &&
      other.button == button &&
      other.height == height &&
      other.standingButton == standingButton &&
      other.standingWidth == standingWidth &&
      other.inset == inset &&
      other.iconSize == iconSize &&
      other.touch == touch;

  @override
  int get hashCode => Object.hash(
    button,
    height,
    standingButton,
    standingWidth,
    inset,
    iconSize,
    touch,
  );
}

/// The box of a message being edited: no title, one round button on the
/// picture, a line for why it was not saved.
@immutable
final class ConfirmBoxEditStyle {
  /// Every value given.
  const ConfirmBoxEditStyle({
    required this.top,
    required this.pill,
    required this.checkTop,
    required this.checkBottom,
    required this.error,
    required this.errorTop,
  });

  /// The item 28 down, a disc of 27 on it, an error of 13 under the field.
  static const ConfirmBoxEditStyle $Desktop = ConfirmBoxEditStyle(
    top: 28,
    pill: ConfirmBoxPillStyle(
      button: 27,
      height: 27,
      standingButton: 27,
      standingWidth: 27,
      inset: 5,
      iconSize: 18,
      touch: 44,
    ),
    checkTop: 15,
    checkBottom: 15,
    error: TextStyle(fontSize: 13),
    errorTop: 5,
  );

  /// The space above the item, where the title is otherwise.
  final double top;

  /// The button on a picture, in place of the box's own.
  final ConfirmBoxPillStyle pill;

  /// The space above the checkbox, in place of [ConfirmBoxCheckStyle.skip].
  final double checkTop;

  /// The space under it.
  final double checkBottom;

  /// The error; its colour is the box's `over`.
  final TextStyle error;

  /// The space above it. Its line is there without an error too, so that the
  /// buttons stay where they are.
  final double errorTop;

  /// This with some values changed.
  ConfirmBoxEditStyle copyWith({
    double? top,
    ConfirmBoxPillStyle? pill,
    double? checkTop,
    double? checkBottom,
    TextStyle? error,
    double? errorTop,
  }) => ConfirmBoxEditStyle(
    top: top ?? this.top,
    pill: pill ?? this.pill,
    checkTop: checkTop ?? this.checkTop,
    checkBottom: checkBottom ?? this.checkBottom,
    error: error ?? this.error,
    errorTop: errorTop ?? this.errorTop,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxEditStyle &&
      other.top == top &&
      other.pill == pill &&
      other.checkTop == checkTop &&
      other.checkBottom == checkBottom &&
      other.error == error &&
      other.errorTop == errorTop;

  @override
  int get hashCode =>
      Object.hash(top, pill, checkTop, checkBottom, error, errorTop);
}

/// A checkbox under the previews.
@immutable
final class ConfirmBoxCheckStyle {
  /// Every value given.
  const ConfirmBoxCheckStyle({
    required this.side,
    required this.line,
    required this.radius,
    required this.tickSize,
    required this.gap,
    required this.skip,
    required this.ink,
    required this.label,
    required this.tick,
  });

  /// A box of 22 that fills in 120 ms, 20 under the one before.
  static const ConfirmBoxCheckStyle $Desktop = ConfirmBoxCheckStyle(
    side: 22,
    line: 2,
    radius: 3,
    tickSize: 16,
    gap: 12,
    skip: 20,
    ink: 6,
    label: TextStyle(fontSize: 14),
    tick: MotionSpec(Duration(milliseconds: 120), Curves.linear),
  );

  /// The side of the box.
  final double side;

  /// The width of its line.
  final double line;

  /// Its corners.
  final double radius;

  /// The size of the tick.
  final double tickSize;

  /// The space between the box and the words.
  final double gap;

  /// The space above each checkbox.
  final double skip;

  /// How far its press reaches around it.
  final double ink;

  /// The words.
  final TextStyle label;

  /// The box filling and the tick coming in.
  final MotionSpec tick;

  /// This with some values changed.
  ConfirmBoxCheckStyle copyWith({
    double? side,
    double? line,
    double? radius,
    double? tickSize,
    double? gap,
    double? skip,
    double? ink,
    TextStyle? label,
    MotionSpec? tick,
  }) => ConfirmBoxCheckStyle(
    side: side ?? this.side,
    line: line ?? this.line,
    radius: radius ?? this.radius,
    tickSize: tickSize ?? this.tickSize,
    gap: gap ?? this.gap,
    skip: skip ?? this.skip,
    ink: ink ?? this.ink,
    label: label ?? this.label,
    tick: tick ?? this.tick,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxCheckStyle &&
      other.side == side &&
      other.line == line &&
      other.radius == radius &&
      other.tickSize == tickSize &&
      other.gap == gap &&
      other.skip == skip &&
      other.ink == ink &&
      other.label == label &&
      other.tick == tick;

  @override
  int get hashCode =>
      Object.hash(side, line, radius, tickSize, gap, skip, ink, label, tick);
}

/// The caption as a field on a line.
@immutable
final class ConfirmBoxFieldStyle {
  /// Every value given.
  const ConfirmBoxFieldStyle({
    required this.minHeight,
    required this.maxHeight,
    required this.padding,
    required this.text,
    required this.hint,
    required this.hintRise,
    required this.hintScale,
    required this.line,
    required this.activeLine,
    required this.change,
    required this.skip,
    required this.emoji,
    required this.emojiTop,
    required this.emojiIcon,
    required this.counter,
  });

  /// 55 to 158 tall, text of 14, the hint 20 up at 0.9 in 150 ms.
  static const ConfirmBoxFieldStyle $Desktop = ConfirmBoxFieldStyle(
    minHeight: 55,
    maxHeight: 158,
    padding: EdgeInsetsDirectional.fromSTEB(1, 26, 31, 4),
    text: TextStyle(fontSize: 13),
    hint: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    hintRise: 20,
    hintScale: 0.9,
    line: 1,
    activeLine: 2,
    change: MotionSpec(Duration(milliseconds: 150), Curves.linear),
    skip: 8,
    emoji: 30,
    emojiTop: 20,
    emojiIcon: 22,
    counter: TextStyle(fontSize: 13),
  );

  /// Its height with one line.
  final double minHeight;

  /// The tallest it grows; then its text scrolls.
  final double maxHeight;

  /// The space around the text, the raised hint in it.
  final EdgeInsetsDirectional padding;

  /// The caption.
  final TextStyle text;

  /// The hint, over the text until the field is typed in.
  final TextStyle hint;

  /// How far it goes up then.
  final double hintRise;

  /// And how small it gets.
  final double hintScale;

  /// The width of the line under the field.
  final double line;

  /// Its width while the field has the focus.
  final double activeLine;

  /// The hint and the line changing.
  final MotionSpec change;

  /// The space above the field.
  final double skip;

  /// The side of the emoji button at its end.
  final double emoji;

  /// The top of that button in the field.
  final double emojiTop;

  /// The size of its glyph.
  final double emojiIcon;

  /// How far the caption is over its limit, under that button.
  final TextStyle counter;

  /// This with some values changed.
  ConfirmBoxFieldStyle copyWith({
    double? minHeight,
    double? maxHeight,
    EdgeInsetsDirectional? padding,
    TextStyle? text,
    TextStyle? hint,
    double? hintRise,
    double? hintScale,
    double? line,
    double? activeLine,
    MotionSpec? change,
    double? skip,
    double? emoji,
    double? emojiTop,
    double? emojiIcon,
    TextStyle? counter,
  }) => ConfirmBoxFieldStyle(
    minHeight: minHeight ?? this.minHeight,
    maxHeight: maxHeight ?? this.maxHeight,
    padding: padding ?? this.padding,
    text: text ?? this.text,
    hint: hint ?? this.hint,
    hintRise: hintRise ?? this.hintRise,
    hintScale: hintScale ?? this.hintScale,
    line: line ?? this.line,
    activeLine: activeLine ?? this.activeLine,
    change: change ?? this.change,
    skip: skip ?? this.skip,
    emoji: emoji ?? this.emoji,
    emojiTop: emojiTop ?? this.emojiTop,
    emojiIcon: emojiIcon ?? this.emojiIcon,
    counter: counter ?? this.counter,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxFieldStyle &&
      other.minHeight == minHeight &&
      other.maxHeight == maxHeight &&
      other.padding == padding &&
      other.text == text &&
      other.hint == hint &&
      other.hintRise == hintRise &&
      other.hintScale == hintScale &&
      other.line == line &&
      other.activeLine == activeLine &&
      other.change == change &&
      other.skip == skip &&
      other.emoji == emoji &&
      other.emojiTop == emojiTop &&
      other.emojiIcon == emojiIcon &&
      other.counter == counter;

  @override
  int get hashCode => Object.hash(
    minHeight,
    maxHeight,
    padding,
    text,
    hint,
    hintRise,
    hintScale,
    line,
    activeLine,
    change,
    skip,
    emoji,
    emojiTop,
    emojiIcon,
    counter,
  );
}

/// The row of words that act: add, cancel, send.
@immutable
final class ConfirmBoxButtonsStyle {
  /// Every value given.
  const ConfirmBoxButtonsStyle({
    required this.padding,
    required this.height,
    required this.sides,
    required this.gap,
    required this.radius,
    required this.label,
  });

  /// 34 tall in a row of 54, semibold 14.
  static const ConfirmBoxButtonsStyle $Desktop = ConfirmBoxButtonsStyle(
    padding: EdgeInsetsDirectional.all(10),
    height: 34,
    sides: 15,
    gap: 6,
    radius: 4,
    label: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
  );

  /// The space around the row.
  final EdgeInsetsDirectional padding;

  /// The height of a button.
  final double height;

  /// The space inside a button, on each side of its words.
  final double sides;

  /// The space between cancel and send.
  final double gap;

  /// The corners of a press.
  final double radius;

  /// The words.
  final TextStyle label;

  /// This with some values changed.
  ConfirmBoxButtonsStyle copyWith({
    EdgeInsetsDirectional? padding,
    double? height,
    double? sides,
    double? gap,
    double? radius,
    TextStyle? label,
  }) => ConfirmBoxButtonsStyle(
    padding: padding ?? this.padding,
    height: height ?? this.height,
    sides: sides ?? this.sides,
    gap: gap ?? this.gap,
    radius: radius ?? this.radius,
    label: label ?? this.label,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxButtonsStyle &&
      other.padding == padding &&
      other.height == height &&
      other.sides == sides &&
      other.gap == gap &&
      other.radius == radius &&
      other.label == label;

  @override
  int get hashCode => Object.hash(padding, height, sides, gap, radius, label);
}

/// The edges of the scrolling previews and their scrollbar.
@immutable
final class ConfirmBoxListStyle {
  /// Every value given.
  const ConfirmBoxListStyle({
    required this.edge,
    required this.edgeFade,
    required this.bar,
    required this.barInset,
    required this.barRadius,
    required this.barHover,
  });

  /// A line of 1 that fades in 200 ms, a bar of 4 in 14.
  static const ConfirmBoxListStyle $Desktop = ConfirmBoxListStyle(
    edge: 1,
    edgeFade: MotionSpec(Duration(milliseconds: 200), Curves.linear),
    bar: 4,
    barInset: 5,
    barRadius: 2,
    barHover: MotionSpec(Duration(milliseconds: 150), Curves.linear),
  );

  /// No line and no bar.
  static const ConfirmBoxListStyle $None = ConfirmBoxListStyle(
    edge: 0,
    edgeFade: MotionSpec(Duration.zero, Curves.linear),
    bar: 0,
    barInset: 0,
    barRadius: 0,
    barHover: MotionSpec(Duration.zero, Curves.linear),
  );

  /// The line between them and what stands above or below, while there is more
  /// on that side; 0 for none.
  final double edge;

  /// That line coming and going.
  final MotionSpec edgeFade;

  /// The width of the scrollbar; 0 for none.
  final double bar;

  /// The space around it.
  final double barInset;

  /// Its corners.
  final double barRadius;

  /// Its colour changing under the pointer.
  final MotionSpec barHover;

  /// This with some values changed.
  ConfirmBoxListStyle copyWith({
    double? edge,
    MotionSpec? edgeFade,
    double? bar,
    double? barInset,
    double? barRadius,
    MotionSpec? barHover,
  }) => ConfirmBoxListStyle(
    edge: edge ?? this.edge,
    edgeFade: edgeFade ?? this.edgeFade,
    bar: bar ?? this.bar,
    barInset: barInset ?? this.barInset,
    barRadius: barRadius ?? this.barRadius,
    barHover: barHover ?? this.barHover,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxListStyle &&
      other.edge == edge &&
      other.edgeFade == edgeFade &&
      other.bar == bar &&
      other.barInset == barInset &&
      other.barRadius == barRadius &&
      other.barHover == barHover;

  @override
  int get hashCode =>
      Object.hash(edge, edgeFade, bar, barInset, barRadius, barHover);
}

/// The line that says a click on a photo edits it.
@immutable
final class ConfirmBoxHintStyle {
  /// Every value given.
  const ConfirmBoxHintStyle({
    required this.top,
    required this.text,
    required this.times,
  });

  /// 13, gone after the editor was opened five times.
  static const ConfirmBoxHintStyle $Desktop = ConfirmBoxHintStyle(
    top: 11,
    text: TextStyle(fontSize: 13),
    times: 5,
  );

  /// The space above it.
  final double top;

  /// Its words.
  final TextStyle text;

  /// How many times the editor is opened before it goes for good.
  final int times;

  /// This with some values changed.
  ConfirmBoxHintStyle copyWith({double? top, TextStyle? text, int? times}) =>
      ConfirmBoxHintStyle(
        top: top ?? this.top,
        text: text ?? this.text,
        times: times ?? this.times,
      );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxHintStyle &&
      other.top == top &&
      other.text == text &&
      other.times == times;

  @override
  int get hashCode => Object.hash(top, text, times);
}

/// The mark on an edited picture.
@immutable
final class ConfirmBoxMarkStyle {
  /// Every value given.
  const ConfirmBoxMarkStyle({
    required this.inset,
    required this.padding,
    required this.radius,
    required this.iconSize,
  });

  /// 12 on a round plate, 6 from the corner.
  static const ConfirmBoxMarkStyle $Desktop = ConfirmBoxMarkStyle(
    inset: 6,
    padding: 3,
    radius: 9,
    iconSize: 12,
  );

  /// The space from the corner of the picture.
  final double inset;

  /// The space around the glyph.
  final double padding;

  /// The corners of its plate.
  final double radius;

  /// The glyph.
  final double iconSize;

  /// This with some values changed.
  ConfirmBoxMarkStyle copyWith({
    double? inset,
    double? padding,
    double? radius,
    double? iconSize,
  }) => ConfirmBoxMarkStyle(
    inset: inset ?? this.inset,
    padding: padding ?? this.padding,
    radius: radius ?? this.radius,
    iconSize: iconSize ?? this.iconSize,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxMarkStyle &&
      other.inset == inset &&
      other.padding == padding &&
      other.radius == radius &&
      other.iconSize == iconSize;

  @override
  int get hashCode => Object.hash(inset, padding, radius, iconSize);
}

/// The dialogs that rename a file and give it a caption.
@immutable
final class ConfirmBoxDialogStyle {
  /// Every value given.
  const ConfirmBoxDialogStyle({
    required this.name,
    required this.caption,
    required this.maxLines,
  });

  /// A name of 14; a caption of 13, up to six lines.
  static const ConfirmBoxDialogStyle $Desktop = ConfirmBoxDialogStyle(
    name: TextStyle(fontSize: 14),
    caption: TextStyle(fontSize: 13),
    maxLines: 6,
  );

  /// The name of a file as it is typed.
  final TextStyle name;

  /// An item's caption as it is typed.
  final TextStyle caption;

  /// How many lines a caption shows before it scrolls.
  final int maxLines;

  /// This with some values changed.
  ConfirmBoxDialogStyle copyWith({
    TextStyle? name,
    TextStyle? caption,
    int? maxLines,
  }) => ConfirmBoxDialogStyle(
    name: name ?? this.name,
    caption: caption ?? this.caption,
    maxLines: maxLines ?? this.maxLines,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxDialogStyle &&
      other.name == name &&
      other.caption == caption &&
      other.maxLines == maxLines;

  @override
  int get hashCode => Object.hash(name, caption, maxLines);
}
