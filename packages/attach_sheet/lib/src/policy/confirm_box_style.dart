import 'package:attach_sheet/src/policy/confirm_box_group_styles.dart';
import 'package:attach_sheet/src/policy/confirm_box_part_styles.dart';
import 'package:attach_sheet/src/policy/confirm_box_shortcut.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditKeys;

/// How the confirm box offers the send options.
enum ConfirmBoxOptions {
  /// "Group items", "Send as documents" and "Remember" checkboxes under the
  /// previews.
  checkboxes,

  /// A More menu in the header: Add, Send as media / file(s), Group /
  /// Ungroup all, spoilers, caption up / down.
  moreMenu,
}

/// How per-item actions show on a preview.
enum ConfirmBoxItemActions {
  /// A pill on every picture, the item's menu and delete, and the menu under
  /// a right click.
  pillAndMenu,

  /// A pill on hover (always on a touch screen).
  hoverPill,
}

/// How the title names what the box sends.
enum ConfirmBoxTitles {
  /// "N photos selected" for photos alone, "N files selected" for anything
  /// else; one item: "Send photo", "Send video", "Send file".
  selected,

  /// "Send N Photos" / "Send N Videos" / "Send N Files" (mixed or
  /// documents), "Send GIF".
  sendCount,
}

/// What stands under the previews.
enum ConfirmBoxFooter {
  /// The caption on a line with an emoji button, then add, cancel and send as
  /// words.
  line,

  /// The chat's composer island with the round send button.
  island,
}

/// The colours of a confirm box, made from the theme by
/// [ConfirmBoxStyle.colors].
@immutable
final class ConfirmBoxColors {
  /// Every value given.
  const ConfirmBoxColors({
    required this.surface,
    required this.shadow,
    required this.title,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.selection,
    required this.icon,
    required this.line,
    required this.edge,
    required this.strip,
    required this.pill,
    required this.onPill,
    required this.pillPress,
    required this.mark,
    required this.onMark,
    required this.press,
    required this.accentPress,
    required this.accentHover,
    required this.bar,
    required this.barHover,
    required this.track,
    required this.trackHover,
    required this.over,
  });

  /// The desktop box: on the base surface, the roles of [palette].
  factory ConfirmBoxColors.desktop(ChromePalette palette, AttachTokens _) =>
      ConfirmBoxColors(
        surface: palette.surface,
        shadow: palette.shadow.withAlpha(0x3B),
        title: palette.onSurface,
        muted: palette.onSurfaceMuted,
        accent: palette.accent,
        onAccent: palette.onAccent,
        selection: palette.accent.withValues(alpha: 0.4),
        icon: palette.iconIdle,
        line: palette.onSurfaceMuted.withValues(alpha: 0.5),
        edge: palette.onSurface.withAlpha(0x18),
        strip: palette.surfaceDim,
        pill: const Color(0x56000000),
        onPill: const Color(0xFFFFFFFF),
        pillPress: const Color(0x40FFFFFF),
        mark: const Color(0x54000000),
        onMark: const Color(0xFFFFFFFF),
        press: ChromeButtonInks.pressOf(palette),
        accentPress: palette.accent.withAlpha(0x29),
        accentHover: palette.accent.withAlpha(0x14),
        bar: palette.onSurface.withAlpha(0x53),
        barHover: palette.onSurface.withAlpha(0x7A),
        track: palette.onSurface.withAlpha(0x1A),
        trackHover: palette.onSurface.withAlpha(0x2C),
        over: palette.destructive,
      );

  /// The web box: on the surface of the attach sheet.
  factory ConfirmBoxColors.web(ChromePalette palette, AttachTokens tokens) =>
      ConfirmBoxColors.desktop(
        palette,
        tokens,
      ).copyWith(surface: tokens.background, pill: palette.shadow);

  /// The box.
  final Color surface;

  /// Its shadow.
  final Color shadow;

  /// The title and the words in the box.
  final Color title;

  /// The size of a file, the hint of the field, the line about editing.
  final Color muted;

  /// What acts, is ticked or has the focus.
  final Color accent;

  /// The tick, and the glyph on a disc.
  final Color onAccent;

  /// What is selected of the caption.
  final Color selection;

  /// The glyphs of the buttons at rest.
  final Color icon;

  /// The line of a checkbox and of the field at rest.
  final Color line;

  /// The line at the edges of the previews.
  final Color edge;

  /// Beside a picture that does not fill its place.
  final Color strip;

  /// The pill over a picture.
  final Color pill;

  /// Its glyphs.
  final Color onPill;

  /// The press of a button of the pill.
  final Color pillPress;

  /// The plate of what a picture says of itself: edited, play, its length.
  final Color mark;

  /// The words and glyphs on it.
  final Color onMark;

  /// The press of a button that is not in the accent.
  final Color press;

  /// The press of what is in the accent.
  final Color accentPress;

  /// Its wash under the pointer.
  final Color accentHover;

  /// The scrollbar.
  final Color bar;

  /// The scrollbar under the pointer.
  final Color barHover;

  /// The way the scrollbar goes along.
  final Color track;

  /// That way under the pointer.
  final Color trackHover;

  /// How far the caption is over its limit.
  final Color over;

  /// This with some values changed.
  ConfirmBoxColors copyWith({
    Color? surface,
    Color? shadow,
    Color? title,
    Color? muted,
    Color? accent,
    Color? onAccent,
    Color? selection,
    Color? icon,
    Color? line,
    Color? edge,
    Color? strip,
    Color? pill,
    Color? onPill,
    Color? pillPress,
    Color? mark,
    Color? onMark,
    Color? press,
    Color? accentPress,
    Color? accentHover,
    Color? bar,
    Color? barHover,
    Color? track,
    Color? trackHover,
    Color? over,
  }) => ConfirmBoxColors(
    surface: surface ?? this.surface,
    shadow: shadow ?? this.shadow,
    title: title ?? this.title,
    muted: muted ?? this.muted,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    selection: selection ?? this.selection,
    icon: icon ?? this.icon,
    line: line ?? this.line,
    edge: edge ?? this.edge,
    strip: strip ?? this.strip,
    pill: pill ?? this.pill,
    onPill: onPill ?? this.onPill,
    pillPress: pillPress ?? this.pillPress,
    mark: mark ?? this.mark,
    onMark: onMark ?? this.onMark,
    press: press ?? this.press,
    accentPress: accentPress ?? this.accentPress,
    accentHover: accentHover ?? this.accentHover,
    bar: bar ?? this.bar,
    barHover: barHover ?? this.barHover,
    track: track ?? this.track,
    trackHover: trackHover ?? this.trackHover,
    over: over ?? this.over,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxColors &&
      other.surface == surface &&
      other.shadow == shadow &&
      other.title == title &&
      other.muted == muted &&
      other.accent == accent &&
      other.onAccent == onAccent &&
      other.selection == selection &&
      other.icon == icon &&
      other.line == line &&
      other.edge == edge &&
      other.strip == strip &&
      other.pill == pill &&
      other.onPill == onPill &&
      other.pillPress == pillPress &&
      other.mark == mark &&
      other.onMark == onMark &&
      other.press == press &&
      other.accentPress == accentPress &&
      other.accentHover == accentHover &&
      other.bar == bar &&
      other.barHover == barHover &&
      other.track == track &&
      other.trackHover == trackHover &&
      other.over == over;

  @override
  int get hashCode => Object.hashAll([
    surface,
    shadow,
    title,
    muted,
    accent,
    onAccent,
    selection,
    icon,
    line,
    edge,
    strip,
    pill,
    onPill,
    pillPress,
    mark,
    onMark,
    press,
    accentPress,
    accentHover,
    bar,
    barHover,
    track,
    trackHover,
    over,
  ]);
}

/// The **confirm box** of one platform family: the modal every intake route
/// leads to on desktop and web, as plain values the sheet policy carries.
///
/// [$Desktop], [$MacOS] and [$Web] are the stock ones. A host changes a part in its own
/// policy:
///
/// ```dart
/// base class MyDesktop extends AttachSheetPolicy$Desktop {
///   const MyDesktop();
///
///   @override
///   ConfirmBoxStyle get confirmBox => ConfirmBoxStyle.$Desktop.copyWith(
///     radius: 12,
///     check: ConfirmBoxCheckStyle.$Desktop.copyWith(side: 20),
///   );
/// }
/// ```
@immutable
final class ConfirmBoxStyle {
  /// Every value given.
  const ConfirmBoxStyle({
    required this.width,
    required this.previewWidth,
    required this.blockSpacing,
    required this.maxHeight,
    required this.windowInset,
    required this.windowSide,
    required this.radius,
    required this.shadowBlur,
    required this.shadowOffset,
    required this.dimOpacity,
    required this.dimCurve,
    required this.wait,
    required this.open,
    required this.close,
    required this.rise,
    required this.dismissesOnOutsideTap,
    required this.colors,
    required this.header,
    required this.list,
    required this.options,
    required this.itemActions,
    required this.titles,
    required this.footer,
    required this.group,
    required this.badges,
    required this.spoiler,
    required this.single,
    required this.row,
    required this.pill,
    required this.check,
    required this.field,
    required this.mark,
    required this.dialog,
    required this.buttons,
    required this.progress,
    required this.hint,
    required this.edit,
    required this.nameLimit,
    required this.dedupesByFacts,
    required this.shortcuts,
    required this.printableKeyFocusesCaption,
    required this.analysedAtOnce,
  });

  /// 364 wide with previews of 308, radius 8 on a scrim of a half, 200 ms in
  /// and out; checkboxes, a pill of the menu and delete, a caption on a line
  /// over text buttons.
  static const ConfirmBoxStyle $Desktop = ConfirmBoxStyle(
    width: 364,
    previewWidth: 308,
    blockSpacing: 10,
    maxHeight: 1280,
    windowInset: 10,
    windowSide: 8,
    radius: 8,
    shadowBlur: 8,
    shadowOffset: Offset(0, 1),
    dimOpacity: 0.5,
    dimCurve: EaseOutCirc(),
    wait: Duration(milliseconds: 200),
    open: MotionSpec(Duration(milliseconds: 200), Curves.linear),
    close: MotionSpec(Duration(milliseconds: 200), Curves.linear),
    rise: 0,
    dismissesOnOutsideTap: false,
    colors: ConfirmBoxColors.desktop,
    header: ConfirmBoxHeaderStyle.$Desktop,
    list: ConfirmBoxListStyle.$Desktop,
    options: ConfirmBoxOptions.checkboxes,
    itemActions: ConfirmBoxItemActions.pillAndMenu,
    titles: ConfirmBoxTitles.selected,
    footer: ConfirmBoxFooter.line,
    group: ConfirmBoxGroupStyle.$Desktop,
    badges: ConfirmBoxBadgeStyle.$Desktop,
    spoiler: MediaSpoilerLook.desktop(),
    single: ConfirmBoxSingleStyle.$Desktop,
    row: ConfirmBoxRowStyle.$Desktop,
    pill: ConfirmBoxPillStyle.$Desktop,
    check: ConfirmBoxCheckStyle.$Desktop,
    field: ConfirmBoxFieldStyle.$Desktop,
    mark: ConfirmBoxMarkStyle.$Desktop,
    dialog: ConfirmBoxDialogStyle.$Desktop,
    buttons: ConfirmBoxButtonsStyle.$Desktop,
    progress: 2,
    hint: ConfirmBoxHintStyle.$Desktop,
    edit: ConfirmBoxEditStyle.$Desktop,
    nameLimit: 64,
    dedupesByFacts: false,
    shortcuts: ConfirmBoxShortcut.standard,
    printableKeyFocusesCaption: false,
    analysedAtOnce: 10,
  );

  /// [$Desktop] as macOS has it: another cursor on a held picture.
  static final ConfirmBoxStyle $MacOS = $Desktop.copyWith(
    group: ConfirmBoxGroupStyle.$MacOS,
  );

  /// 420 wide with previews of 384, radius 40 on a scrim of 30 %, a rise of 48
  /// over 150 ms; a More menu, a pill under the pointer, the composer island.
  static const ConfirmBoxStyle $Web = ConfirmBoxStyle(
    width: 420,
    previewWidth: 384,
    blockSpacing: 8,
    maxHeight: null,
    windowInset: 24,
    windowSide: 8,
    radius: 40,
    shadowBlur: 24,
    shadowOffset: Offset.zero,
    dimOpacity: 0.3,
    dimCurve: Curves.ease,
    wait: Duration(milliseconds: 200),
    open: MotionSpec(Duration(milliseconds: 150), Cubic(0.4, 0, 0.2, 1)),
    close: MotionSpec(Duration(milliseconds: 150), Cubic(0.4, 0, 0.2, 1)),
    rise: 48,
    dismissesOnOutsideTap: true,
    colors: ConfirmBoxColors.web,
    header: ConfirmBoxHeaderStyle.$Web,
    list: ConfirmBoxListStyle.$None,
    options: ConfirmBoxOptions.moreMenu,
    itemActions: ConfirmBoxItemActions.hoverPill,
    titles: ConfirmBoxTitles.sendCount,
    footer: ConfirmBoxFooter.island,
    group: ConfirmBoxGroupStyle.$Web,
    badges: null,
    spoiler: MediaSpoilerLook.desktop(),
    single: ConfirmBoxSingleStyle.$Web,
    row: ConfirmBoxRowStyle.$Web,
    pill: ConfirmBoxPillStyle.$Desktop,
    check: ConfirmBoxCheckStyle.$Desktop,
    field: ConfirmBoxFieldStyle.$Desktop,
    mark: ConfirmBoxMarkStyle.$Desktop,
    dialog: ConfirmBoxDialogStyle.$Desktop,
    buttons: ConfirmBoxButtonsStyle.$Desktop,
    progress: 2,
    hint: null,
    edit: null,
    nameLimit: 64,
    dedupesByFacts: true,
    shortcuts: ConfirmBoxShortcut.standard,
    printableKeyFocusesCaption: true,
    analysedAtOnce: 10,
  );

  /// The box's width.
  final double width;

  /// The width of its previews and its field.
  final double previewWidth;

  /// The space between preview blocks.
  final double blockSpacing;

  /// The tallest the box grows before its previews scroll; null for the window
  /// less [windowInset].
  final double? maxHeight;

  /// The least space to the edges of the window above and below.
  final double windowInset;

  /// The least space to its sides.
  final double windowSide;

  /// The box's corner radius.
  final double radius;

  /// How soft its shadow is.
  final double shadowBlur;

  /// Where its shadow falls.
  final Offset shadowOffset;

  /// How dark the scrim behind it gets.
  final double dimOpacity;

  /// How the scrim comes and goes, over the time of [open] and [close].
  final Curve dimCurve;

  /// The longest it waits, before it comes in, for the size and the length of
  /// what it shows (`ConfirmBoxController.readFacts`). What is not read by then
  /// takes its place when it is.
  final Duration wait;

  /// The box coming in.
  final MotionSpec open;

  /// The box leaving.
  final MotionSpec close;

  /// How far below its place it starts (a fade only under reduced motion).
  final double rise;

  /// Whether a click outside the box closes it.
  final bool dismissesOnOutsideTap;

  /// Its colours, by the roles of the theme.
  final ConfirmBoxColors Function(ChromePalette palette, AttachTokens tokens)
  colors;

  /// The title and the options button.
  final ConfirmBoxHeaderStyle header;

  /// The edges of the scrolling previews.
  final ConfirmBoxListStyle list;

  /// Where the send options are.
  final ConfirmBoxOptions options;

  /// How a preview's own actions show.
  final ConfirmBoxItemActions itemActions;

  /// The title rule.
  final ConfirmBoxTitles titles;

  /// What stands under the previews.
  final ConfirmBoxFooter footer;

  /// A media group, and how its pictures are put in another order.
  final ConfirmBoxGroupStyle group;

  /// What a picture says of itself; null for the mark of an edit alone.
  final ConfirmBoxBadgeStyle? badges;

  /// The veil over a picture under a spoiler; null to show it as it is.
  final MediaSpoilerLook? spoiler;

  /// A photo or a video on its own.
  final ConfirmBoxSingleStyle single;

  /// A file row.
  final ConfirmBoxRowStyle row;

  /// The buttons over a picture.
  final ConfirmBoxPillStyle pill;

  /// A checkbox.
  final ConfirmBoxCheckStyle check;

  /// The caption of [ConfirmBoxFooter.line].
  final ConfirmBoxFieldStyle field;

  /// The mark on an edited picture.
  final ConfirmBoxMarkStyle mark;

  /// The dialogs about a file.
  final ConfirmBoxDialogStyle dialog;

  /// The buttons of [ConfirmBoxFooter.line].
  final ConfirmBoxButtonsStyle buttons;

  /// How thick the line is that tells how much of a send is prepared.
  final double progress;

  /// The line about editing a photo; null for none.
  final ConfirmBoxHintStyle? hint;

  /// The box of a message being edited; null for this box with a title that
  /// says what takes the place of what.
  final ConfirmBoxEditStyle? edit;

  /// The longest name a file is given, its ending included.
  final int nameLimit;

  /// Whether an item already in the box (same name, size and modified time) is
  /// not added twice.
  final bool dedupesByFacts;

  /// The keys of the box, by what they ask for.
  final Map<ConfirmBoxShortcut, List<EditKeys>> shortcuts;

  /// Whether a printable key pressed outside the caption focuses it.
  final bool printableKeyFocusesCaption;

  /// How many items are analysed at once before the rest stream in.
  final int analysedAtOnce;

  /// This as the box of a message being edited, [edit]'s parts in their
  /// places; itself without one.
  ConfirmBoxStyle get editing => switch (edit) {
    final edit? => copyWith(
      pill: edit.pill,
      check: check.copyWith(skip: edit.checkTop),
    ),
    null => this,
  };

  /// This with some values changed.
  ConfirmBoxStyle copyWith({
    double? width,
    double? previewWidth,
    double? blockSpacing,
    ValueGetter<double?>? maxHeight,
    double? windowInset,
    double? windowSide,
    double? radius,
    double? shadowBlur,
    Offset? shadowOffset,
    double? dimOpacity,
    Curve? dimCurve,
    Duration? wait,
    MotionSpec? open,
    MotionSpec? close,
    double? rise,
    bool? dismissesOnOutsideTap,
    ConfirmBoxColors Function(ChromePalette palette, AttachTokens tokens)?
    colors,
    ConfirmBoxHeaderStyle? header,
    ConfirmBoxListStyle? list,
    ConfirmBoxOptions? options,
    ConfirmBoxItemActions? itemActions,
    ConfirmBoxTitles? titles,
    ConfirmBoxFooter? footer,
    ConfirmBoxGroupStyle? group,
    ValueGetter<ConfirmBoxBadgeStyle?>? badges,
    ValueGetter<MediaSpoilerLook?>? spoiler,
    ConfirmBoxSingleStyle? single,
    ConfirmBoxRowStyle? row,
    ConfirmBoxPillStyle? pill,
    ConfirmBoxCheckStyle? check,
    ConfirmBoxFieldStyle? field,
    ConfirmBoxMarkStyle? mark,
    ConfirmBoxDialogStyle? dialog,
    ConfirmBoxButtonsStyle? buttons,
    double? progress,
    ValueGetter<ConfirmBoxHintStyle?>? hint,
    ValueGetter<ConfirmBoxEditStyle?>? edit,
    int? nameLimit,
    bool? dedupesByFacts,
    Map<ConfirmBoxShortcut, List<EditKeys>>? shortcuts,
    bool? printableKeyFocusesCaption,
    int? analysedAtOnce,
  }) => ConfirmBoxStyle(
    width: width ?? this.width,
    previewWidth: previewWidth ?? this.previewWidth,
    blockSpacing: blockSpacing ?? this.blockSpacing,
    maxHeight: maxHeight == null ? this.maxHeight : maxHeight(),
    windowInset: windowInset ?? this.windowInset,
    windowSide: windowSide ?? this.windowSide,
    radius: radius ?? this.radius,
    shadowBlur: shadowBlur ?? this.shadowBlur,
    shadowOffset: shadowOffset ?? this.shadowOffset,
    dimOpacity: dimOpacity ?? this.dimOpacity,
    dimCurve: dimCurve ?? this.dimCurve,
    wait: wait ?? this.wait,
    open: open ?? this.open,
    close: close ?? this.close,
    rise: rise ?? this.rise,
    dismissesOnOutsideTap: dismissesOnOutsideTap ?? this.dismissesOnOutsideTap,
    colors: colors ?? this.colors,
    header: header ?? this.header,
    list: list ?? this.list,
    options: options ?? this.options,
    itemActions: itemActions ?? this.itemActions,
    titles: titles ?? this.titles,
    footer: footer ?? this.footer,
    group: group ?? this.group,
    badges: badges == null ? this.badges : badges(),
    spoiler: spoiler == null ? this.spoiler : spoiler(),
    single: single ?? this.single,
    row: row ?? this.row,
    pill: pill ?? this.pill,
    check: check ?? this.check,
    field: field ?? this.field,
    mark: mark ?? this.mark,
    dialog: dialog ?? this.dialog,
    buttons: buttons ?? this.buttons,
    progress: progress ?? this.progress,
    hint: hint == null ? this.hint : hint(),
    edit: edit == null ? this.edit : edit(),
    nameLimit: nameLimit ?? this.nameLimit,
    dedupesByFacts: dedupesByFacts ?? this.dedupesByFacts,
    shortcuts: shortcuts ?? this.shortcuts,
    printableKeyFocusesCaption:
        printableKeyFocusesCaption ?? this.printableKeyFocusesCaption,
    analysedAtOnce: analysedAtOnce ?? this.analysedAtOnce,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxStyle &&
      other.width == width &&
      other.previewWidth == previewWidth &&
      other.blockSpacing == blockSpacing &&
      other.maxHeight == maxHeight &&
      other.windowInset == windowInset &&
      other.windowSide == windowSide &&
      other.radius == radius &&
      other.shadowBlur == shadowBlur &&
      other.shadowOffset == shadowOffset &&
      other.dimOpacity == dimOpacity &&
      other.dimCurve == dimCurve &&
      other.wait == wait &&
      other.open == open &&
      other.close == close &&
      other.rise == rise &&
      other.dismissesOnOutsideTap == dismissesOnOutsideTap &&
      other.colors == colors &&
      other.header == header &&
      other.list == list &&
      other.options == options &&
      other.itemActions == itemActions &&
      other.titles == titles &&
      other.footer == footer &&
      other.group == group &&
      other.badges == badges &&
      other.spoiler == spoiler &&
      other.single == single &&
      other.row == row &&
      other.pill == pill &&
      other.check == check &&
      other.field == field &&
      other.mark == mark &&
      other.dialog == dialog &&
      other.buttons == buttons &&
      other.progress == progress &&
      other.hint == hint &&
      other.edit == edit &&
      other.nameLimit == nameLimit &&
      other.dedupesByFacts == dedupesByFacts &&
      ConfirmBoxShortcut.areSame(other.shortcuts, shortcuts) &&
      other.printableKeyFocusesCaption == printableKeyFocusesCaption &&
      other.analysedAtOnce == analysedAtOnce;

  @override
  int get hashCode => Object.hashAll([
    width,
    previewWidth,
    blockSpacing,
    maxHeight,
    windowInset,
    windowSide,
    radius,
    shadowBlur,
    shadowOffset,
    dimOpacity,
    dimCurve,
    wait,
    open,
    close,
    rise,
    dismissesOnOutsideTap,
    colors,
    header,
    list,
    options,
    itemActions,
    titles,
    footer,
    group,
    badges,
    spoiler,
    single,
    row,
    pill,
    check,
    field,
    mark,
    dialog,
    buttons,
    progress,
    hint,
    edit,
    nameLimit,
    dedupesByFacts,
    Object.hashAllUnordered(shortcuts.keys),
    printableKeyFocusesCaption,
    analysedAtOnce,
  ]);
}
