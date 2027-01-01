import 'package:chat_ui/src/speech_settings/speech_language_row.dart';
import 'package:chat_ui/src/speech_settings/speech_privacy.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

/// Makes the colours of the speech settings of the palette they stand in.
typedef SpeechSettingsPalette =
    SpeechSettingsColors Function(ChromePalette palette);

/// The colours of the speech settings and of the privacy text.
@immutable
final class SpeechSettingsColors extends Equatable {
  /// Colours, each given.
  const SpeechSettingsColors({
    required this.card,
    required this.heading,
    required this.text,
    required this.second,
    required this.accent,
    required this.onAccent,
    required this.idle,
    required this.danger,
    required this.press,
    required this.hover,
    required this.lit,
    required this.barrier,
  });

  /// Rows on the surface, the words over them in the accent.
  factory SpeechSettingsColors.standard(ChromePalette palette) =>
      SpeechSettingsColors(
        card: palette.surface,
        heading: palette.accent,
        text: palette.onSurface,
        second: palette.onSurfaceMuted,
        accent: palette.accent,
        onAccent: palette.onAccent,
        idle: palette.iconIdle,
        danger: palette.destructive,
        press: ChromeButtonInks.pressOf(palette),
        hover: ChromeButtonInks.hoverOf(palette),
        lit: palette.accent.withValues(alpha: 0.18),
        barrier: const Color(0x66000000),
      );

  /// Behind the rows.
  final Color card;

  /// The words over a section.
  final Color heading;

  /// A row's words.
  final Color text;

  /// Quiet words.
  final Color second;

  /// What is chosen and what can be done.
  final Color accent;

  /// On the accent.
  final Color onAccent;

  /// What is off, and the rest of a ring.
  final Color idle;

  /// Deleting, and what went wrong.
  final Color danger;

  /// A press.
  final Color press;

  /// Under a mouse.
  final Color hover;

  /// Behind the row the settings were opened at, as it goes out.
  final Color lit;

  /// Over the screen behind the privacy text.
  final Color barrier;

  /// These colours with the given ones replaced.
  SpeechSettingsColors copyWith({
    Color? card,
    Color? heading,
    Color? text,
    Color? second,
    Color? accent,
    Color? onAccent,
    Color? idle,
    Color? danger,
    Color? press,
    Color? hover,
    Color? lit,
    Color? barrier,
  }) => SpeechSettingsColors(
    card: card ?? this.card,
    heading: heading ?? this.heading,
    text: text ?? this.text,
    second: second ?? this.second,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    idle: idle ?? this.idle,
    danger: danger ?? this.danger,
    press: press ?? this.press,
    hover: hover ?? this.hover,
    lit: lit ?? this.lit,
    barrier: barrier ?? this.barrier,
  );

  @override
  List<Object?> get props => [
    card,
    heading,
    text,
    second,
    accent,
    onAccent,
    idle,
    danger,
    press,
    hover,
    lit,
    barrier,
  ];
}

/// The look of a switch of the speech settings.
@immutable
final class SpeechSwitchStyle extends Equatable {
  /// The stock look, each part of which may be another one.
  const SpeechSwitchStyle({
    this.width = 40,
    this.height = 24,
    this.gap = 3,
    this.offAlpha = 0.4,
    this.curve = Curves.easeOut,
  });

  /// Across.
  final double width;

  /// Its height; its ends are round.
  final double height;

  /// Around the knob.
  final double gap;

  /// How opaque it is while off.
  final double offAlpha;

  /// How the knob moves.
  final Curve curve;

  /// The knob's diameter.
  double get knob => height - gap * 2;

  @override
  List<Object?> get props => [width, height, gap, offAlpha, curve];
}

/// The look of the privacy text.
@immutable
final class SpeechPrivacyStyle extends Equatable {
  /// The stock look, each part of which may be another one.
  const SpeechPrivacyStyle({
    this.maxWidth = 420,
    this.radius = 20,
    this.padding = const EdgeInsets.fromLTRB(24, 24, 24, 16),
    this.pictureHeight = 132,
    this.titleSize = 20,
    this.pointTitleSize = 15,
    this.pointTextSize = 14,
    this.pointGlyph = 24,
    this.pointGap = 18,
    this.buttonHeight = 48,
    this.sheetMaxWidth = 630,
    this.boxMargin = 48,
    this.pictureGap = 20,
    this.titleWeight = FontWeight.w700,
    this.titleGap = 22,
    this.pointTitleWeight = FontWeight.w600,
    this.pointTextGap = 3,
    this.pointTextHeight = 1.35,
    this.pointGlyphGap = 16,
    this.buttonGap = 8,
    this.buttonPadding = 20,
    this.buttonTextSize = 16,
    this.buttonWeight = FontWeight.w600,
    this.loop = const Duration(seconds: 7),
    this.opening = const ChromeSheetOpening.slide(
      open: Duration(milliseconds: 350),
      close: Duration(milliseconds: 220),
    ),
    this.boxOpening = const Duration(milliseconds: 180),
  });

  /// The widest it grows.
  final double maxWidth;

  /// The sheet's corners.
  final double radius;

  /// Around what it says.
  final EdgeInsets padding;

  /// The height of the picture on top.
  final double pictureHeight;

  /// The title's text.
  final double titleSize;

  /// The title of a point.
  final double pointTitleSize;

  /// The words of a point.
  final double pointTextSize;

  /// The glyph of a point.
  final double pointGlyph;

  /// Between two points.
  final double pointGap;

  /// The button that closes it.
  final double buttonHeight;

  /// The widest the sheet grows, in a compact window.
  final double sheetMaxWidth;

  /// What is left over and under the box together, in a wider one.
  final double boxMargin;

  /// Under the picture.
  final double pictureGap;

  /// The weight of the title.
  final FontWeight titleWeight;

  /// Under the title.
  final double titleGap;

  /// The weight of the title of a point.
  final FontWeight pointTitleWeight;

  /// Between the title of a point and its words.
  final double pointTextGap;

  /// The line height of the words of a point.
  final double pointTextHeight;

  /// After the glyph of a point.
  final double pointGlyphGap;

  /// Over the button.
  final double buttonGap;

  /// Beside the words of the button.
  final double buttonPadding;

  /// The words of the button.
  final double buttonTextSize;

  /// Their weight.
  final FontWeight buttonWeight;

  /// How long the picture takes before it starts again.
  final Duration loop;

  /// How the sheet comes and goes, in a compact window.
  final ChromeSheetOpening opening;

  /// How long the box takes to, in a wider one.
  final Duration boxOpening;

  @override
  List<Object?> get props => [
    maxWidth,
    radius,
    padding,
    pictureHeight,
    titleSize,
    pointTitleSize,
    pointTextSize,
    pointGlyph,
    pointGap,
    buttonHeight,
    sheetMaxWidth,
    boxMargin,
    pictureGap,
    titleWeight,
    titleGap,
    pointTitleWeight,
    pointTextGap,
    pointTextHeight,
    pointGlyphGap,
    buttonGap,
    buttonPadding,
    buttonTextSize,
    buttonWeight,
    loop,
    opening,
    boxOpening,
  ];
}

/// How the speech settings look: every size, colour, glyph and motion.
@immutable
final class SpeechSettingsStyle extends Equatable {
  /// The stock look, each part of which may be another one.
  const SpeechSettingsStyle({
    this.colors = SpeechSettingsColors.standard,
    this.rowHeight = 52,
    this.inset = 20,
    this.textInset = 56,
    this.verticalPadding = 8,
    this.headingSize = 14,
    this.textSize = 16,
    this.secondSize = 13,
    this.markSize = 22,
    this.control = 40,
    this.controlGlyph = 20,
    this.controlEnd = 10,
    this.ring = 28,
    this.ringStroke = 2.5,
    this.ringGlyph = 14,
    this.sectionGap = 12,
    this.headingWeight = FontWeight.w600,
    this.headingTop = 15,
    this.headingBottom = 8,
    this.footerTop = 10,
    this.secondGap = 2,
    this.trailingGap = 12,
    this.toggle = const SpeechSwitchStyle(),
    this.ringRest = 0.3,
    this.change = const Duration(milliseconds: 180),
    this.bringIn = const Duration(milliseconds: 300),
    this.light = const Duration(milliseconds: 1600),
    this.menu = const GlassMenuLook(),
    this.actionIcons = const {
      SpeechLanguageAction.download: ChromeIconId.save,
      SpeechLanguageAction.pause: ChromeIconId.pause,
      SpeechLanguageAction.resume: ChromeIconId.save,
      SpeechLanguageAction.update: ChromeIconId.save,
      SpeechLanguageAction.retry: ChromeIconId.retry,
    },
    this.topicIcons = const {
      SpeechPrivacyTopic.onDevice: ChromeIconId.lock,
      SpeechPrivacyTopic.server: ChromeIconId.openExternal,
      SpeechPrivacyTopic.publicModels: ChromeIconId.save,
      SpeechPrivacyTopic.hostModels: ChromeIconId.save,
      SpeechPrivacyTopic.ownChoice: ChromeIconId.select,
    },
    this.privacy = const SpeechPrivacyStyle(),
  });

  /// The colours. A static function, so that two styles of one are equal.
  final SpeechSettingsPalette colors;

  /// The least height of a row.
  final double rowHeight;

  /// From the side to a row's words, and after its end.
  final double inset;

  /// From the side to the words of a row with a mark before them.
  final double textInset;

  /// Over and under the words of a row.
  final double verticalPadding;

  /// The words over a section.
  final double headingSize;

  /// A row's words.
  final double textSize;

  /// Its second line, and the words under a section.
  final double secondSize;

  /// The mark of what is chosen.
  final double markSize;

  /// The side of a control at a row's end.
  final double control;

  /// The glyph of a control.
  final double controlGlyph;

  /// After the last control.
  final double controlEnd;

  /// Across the ring of a download.
  final double ring;

  /// The ring's line.
  final double ringStroke;

  /// The glyph in the ring.
  final double ringGlyph;

  /// Between two sections.
  final double sectionGap;

  /// The weight of the words over a section.
  final FontWeight headingWeight;

  /// Over them.
  final double headingTop;

  /// Under them.
  final double headingBottom;

  /// Over the words under a section.
  final double footerTop;

  /// Over the second line of a row.
  final double secondGap;

  /// Before what stands at the end of a row.
  final double trailingGap;

  /// The switch.
  final SpeechSwitchStyle toggle;

  /// How opaque the rest of a ring is.
  final double ringRest;

  /// How long a mark, a switch and a ring take to change.
  final Duration change;

  /// How long the list takes to bring in the row it was opened at.
  final Duration bringIn;

  /// How long that row's light takes to go out.
  final Duration light;

  /// The menu of a language.
  final ChromeMenuLook menu;

  /// The glyph of each thing a control does.
  final Map<SpeechLanguageAction, ChromeIconId> actionIcons;

  /// The glyph of each point of the privacy text.
  final Map<SpeechPrivacyTopic, ChromeIconId> topicIcons;

  /// The privacy text.
  final SpeechPrivacyStyle privacy;

  /// This style with the given parts replaced.
  SpeechSettingsStyle copyWith({
    SpeechSettingsPalette? colors,
    double? rowHeight,
    double? inset,
    double? textInset,
    double? verticalPadding,
    double? headingSize,
    double? textSize,
    double? secondSize,
    double? markSize,
    double? control,
    double? controlGlyph,
    double? controlEnd,
    double? ring,
    double? ringStroke,
    double? ringGlyph,
    double? sectionGap,
    FontWeight? headingWeight,
    double? headingTop,
    double? headingBottom,
    double? footerTop,
    double? secondGap,
    double? trailingGap,
    SpeechSwitchStyle? toggle,
    double? ringRest,
    Duration? change,
    Duration? bringIn,
    Duration? light,
    ChromeMenuLook? menu,
    Map<SpeechLanguageAction, ChromeIconId>? actionIcons,
    Map<SpeechPrivacyTopic, ChromeIconId>? topicIcons,
    SpeechPrivacyStyle? privacy,
  }) => SpeechSettingsStyle(
    colors: colors ?? this.colors,
    rowHeight: rowHeight ?? this.rowHeight,
    inset: inset ?? this.inset,
    textInset: textInset ?? this.textInset,
    verticalPadding: verticalPadding ?? this.verticalPadding,
    headingSize: headingSize ?? this.headingSize,
    textSize: textSize ?? this.textSize,
    secondSize: secondSize ?? this.secondSize,
    markSize: markSize ?? this.markSize,
    control: control ?? this.control,
    controlGlyph: controlGlyph ?? this.controlGlyph,
    controlEnd: controlEnd ?? this.controlEnd,
    ring: ring ?? this.ring,
    ringStroke: ringStroke ?? this.ringStroke,
    ringGlyph: ringGlyph ?? this.ringGlyph,
    sectionGap: sectionGap ?? this.sectionGap,
    headingWeight: headingWeight ?? this.headingWeight,
    headingTop: headingTop ?? this.headingTop,
    headingBottom: headingBottom ?? this.headingBottom,
    footerTop: footerTop ?? this.footerTop,
    secondGap: secondGap ?? this.secondGap,
    trailingGap: trailingGap ?? this.trailingGap,
    toggle: toggle ?? this.toggle,
    ringRest: ringRest ?? this.ringRest,
    change: change ?? this.change,
    bringIn: bringIn ?? this.bringIn,
    light: light ?? this.light,
    menu: menu ?? this.menu,
    actionIcons: actionIcons ?? this.actionIcons,
    topicIcons: topicIcons ?? this.topicIcons,
    privacy: privacy ?? this.privacy,
  );

  @override
  List<Object?> get props => [
    colors,
    rowHeight,
    inset,
    textInset,
    verticalPadding,
    headingSize,
    textSize,
    secondSize,
    markSize,
    control,
    controlGlyph,
    controlEnd,
    ring,
    ringStroke,
    ringGlyph,
    sectionGap,
    headingWeight,
    headingTop,
    headingBottom,
    footerTop,
    secondGap,
    trailingGap,
    toggle,
    ringRest,
    change,
    bringIn,
    light,
    menu,
    actionIcons,
    topicIcons,
    privacy,
  ];
}
