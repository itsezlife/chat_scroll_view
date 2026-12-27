import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What the folder tabs do with the width they leave when all of them fit.
enum ChatListTabsSpare {
  /// Each tab gets the same share on top of its own width.
  split,

  /// The tabs are all of one width.
  equal,

  /// The tabs keep their widths, from the start.
  leave,
}

/// What is drawn behind the folder tabs' strip, over the rows.
enum ChatListTabsBackdrop {
  /// Nothing: the strip lies on a card of the host's.
  none,

  /// The list's colour falling to nothing (`ChatListTopFade`): the rows
  /// scroll away under the strip.
  fade,

  /// The list's colour, whole: no row shows under the strip.
  solid,
}

/// Which colours the folder tabs take from the theme.
enum ChatListTabsInk {
  /// The shown tab in `ChatListTokens.tabActive`, the others in
  /// `ChatListTokens.tabInactive`, the indicator in
  /// `ChatListTokens.tabLine`, a counter in its title's colour.
  accent,

  /// Every title in `ChatListTokens.title`, the indicator a shade of it, a
  /// counter in the row badges' colours.
  plain,
}

/// What a folder tab draws under a pointer.
enum ChatListTabsPress {
  /// Nothing: the slide to the tab is its answer.
  none,

  /// A fill while a mouse is over the tab, pressed or not; nothing under a
  /// finger.
  hover,

  /// The platform's press ink ([ChromeInk]).
  ink,
}

/// The look of the folder tabs apart from their colours: the strip and its
/// glass, a tab's sizes, the indicator, the counters, and the slide between
/// two tabs.
///
/// A value: the presets are the platforms' ([forPlatform]); a host changes
/// one ([copyWith]) or gives its own.
@immutable
final class ChatListFilterTabsStyle {
  /// A style with every part given.
  const ChatListFilterTabsStyle({
    required this.height,
    required this.insets,
    required this.material,
    required this.cornerRadius,
    required this.clipInset,
    required this.clipRadius,
    required this.backdrop,
    required this.spare,
    required this.ink,
    required this.listPadding,
    required this.tabPadding,
    required this.minContent,
    required this.titleSize,
    required this.titleWeight,
    required this.indicatorHeight,
    required this.indicatorRadius,
    required this.indicatorInset,
    required this.indicatorOpacity,
    required this.indicatorAlignment,
    required this.indicatorOver,
    required this.counterHeight,
    required this.counterGap,
    required this.counterPadding,
    required this.counterMinText,
    required this.counterTextSize,
    required this.press,
    required this.slide,
  });

  /// The preset of [platform]; [web] is the browser on any platform.
  factory ChatListFilterTabsStyle.forPlatform(
    TargetPlatform platform, {
    bool web = kIsWeb,
  }) => web
      ? webApp
      : switch (platform) {
          TargetPlatform.android || TargetPlatform.fuchsia => android,
          TargetPlatform.iOS => iOS,
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux => desktop,
        };

  /// A glass pill 36.7 tall over a fade; the indicator fills its tab and
  /// stands 4.33 in from the glass all round, tinting the title under it.
  static const ChatListFilterTabsStyle android = ChatListFilterTabsStyle(
    height: 50,
    insets: EdgeInsets.symmetric(horizontal: 10.666, vertical: 6.666),
    material: GlassMaterial.topTabs,
    cornerRadius: 18,
    clipInset: 2.334,
    clipRadius: 16,
    backdrop: ChatListTabsBackdrop.fade,
    spare: ChatListTabsSpare.split,
    ink: ChatListTabsInk.accent,
    listPadding: 4.834,
    tabPadding: 24,
    minContent: 16,
    titleSize: 14,
    titleWeight: FontWeight.w500,
    indicatorHeight: 28,
    indicatorRadius: 14,
    indicatorInset: -0.5,
    indicatorOpacity: 31 / 255,
    indicatorAlignment: Alignment.center,
    indicatorOver: true,
    counterHeight: 17.333,
    counterGap: 5,
    counterPadding: 5,
    counterMinText: 7.333,
    counterTextSize: 11,
    press: ChatListTabsPress.none,
    slide: ChromeFilterTabsTiming.tap,
  );

  /// A row 40 tall on the card the panels under it share; tabs of one width
  /// when they fit, the indicator 3 in from the card.
  static const ChatListFilterTabsStyle iOS = ChatListFilterTabsStyle(
    height: 40,
    insets: EdgeInsets.zero,
    material: null,
    cornerRadius: 20,
    clipInset: 3,
    clipRadius: 17,
    backdrop: ChatListTabsBackdrop.none,
    spare: ChatListTabsSpare.equal,
    ink: ChatListTabsInk.plain,
    listPadding: 3,
    tabPadding: 32,
    minContent: 0,
    titleSize: 15,
    titleWeight: FontWeight.w500,
    indicatorHeight: 34,
    indicatorRadius: 17,
    indicatorInset: 0,
    indicatorOpacity: 0.1,
    indicatorAlignment: Alignment.center,
    indicatorOver: false,
    counterHeight: 17.333,
    counterGap: 5,
    counterPadding: 5,
    counterMinText: 7.333,
    counterTextSize: 12,
    press: ChatListTabsPress.none,
    slide: MotionSpec(Duration(milliseconds: 400), Cubic(0.38, 0.7, 0.125, 1)),
  );

  /// Words over a line, from the start, on the list's own colour.
  static const ChatListFilterTabsStyle desktop = ChatListFilterTabsStyle(
    height: 33,
    insets: EdgeInsets.zero,
    material: null,
    cornerRadius: 0,
    clipInset: 0,
    clipRadius: 0,
    backdrop: ChatListTabsBackdrop.solid,
    spare: ChatListTabsSpare.leave,
    ink: ChatListTabsInk.accent,
    listPadding: 9,
    tabPadding: 18,
    minContent: 0,
    titleSize: 13,
    titleWeight: FontWeight.w600,
    indicatorHeight: 3,
    indicatorRadius: 2,
    indicatorInset: 9,
    indicatorOpacity: 1,
    indicatorAlignment: Alignment.bottomCenter,
    indicatorOver: false,
    counterHeight: 16,
    counterGap: 5,
    counterPadding: 5,
    counterMinText: 6,
    counterTextSize: 11,
    press: ChatListTabsPress.ink,
    slide: MotionSpec(Duration(milliseconds: 150), Curves.linear),
  );

  /// A plate 48 tall, 8 clear all round, its tabs 40.
  static const ChatListFilterTabsStyle webApp = ChatListFilterTabsStyle(
    height: 64,
    insets: EdgeInsets.all(8),
    material: GlassMaterial.topPanel,
    cornerRadius: 24,
    clipInset: 0,
    clipRadius: 24,
    backdrop: ChatListTabsBackdrop.fade,
    spare: ChatListTabsSpare.split,
    ink: ChatListTabsInk.accent,
    listPadding: 0,
    tabPadding: 40,
    minContent: 1,
    titleSize: 16,
    titleWeight: FontWeight.w500,
    indicatorHeight: 40,
    indicatorRadius: 20,
    indicatorInset: 4,
    indicatorOpacity: 0.12,
    indicatorAlignment: Alignment.center,
    indicatorOver: false,
    counterHeight: 20,
    counterGap: 5,
    counterPadding: 6,
    counterMinText: 8,
    counterTextSize: 12,
    press: ChatListTabsPress.hover,
    slide: MotionSpec(Duration(milliseconds: 200), Curves.easeInOut),
  );

  /// The strip's height.
  final double height;

  /// The room around the glass, from the strip's edges.
  final EdgeInsets insets;

  /// The glass the tabs lie on, or null for none.
  final GlassMaterial? material;

  /// The glass's corners.
  final double cornerRadius;

  /// How far inside the glass the tabs are cut off as they scroll.
  final double clipInset;

  /// The corners they are cut off by.
  final double clipRadius;

  /// What is drawn behind the strip.
  final ChatListTabsBackdrop backdrop;

  /// What the spare width goes to when the tabs fit.
  final ChatListTabsSpare spare;

  /// The colours the tabs take.
  final ChatListTabsInk ink;

  /// The tabs' room from the glass's ends.
  final double listPadding;

  /// A tab's room around its title and counter, half each side.
  final double tabPadding;

  /// The narrowest a tab's title and counter get.
  final double minContent;

  /// The title's size.
  final double titleSize;

  /// The title's weight.
  final FontWeight titleWeight;

  /// The indicator's height.
  final double indicatorHeight;

  /// The indicator's corners; under a line only the upper ones are round.
  final double indicatorRadius;

  /// How far inside its tab the indicator starts and ends; negative reaches
  /// past it.
  final double indicatorInset;

  /// The indicator's opacity over its colour.
  final double indicatorOpacity;

  /// Where the indicator stands in the strip's height.
  final Alignment indicatorAlignment;

  /// Whether the indicator is drawn over the titles, tinting them.
  final bool indicatorOver;

  /// A counter's height.
  final double counterHeight;

  /// A counter's room after the title.
  final double counterGap;

  /// A counter's room each side of its digits.
  final double counterPadding;

  /// The narrowest a counter's digits' slot gets.
  final double counterMinText;

  /// The digits' size.
  final double counterTextSize;

  /// What a tab draws under a press or the mouse, in
  /// `ChatListTokens.tabPressed` and the indicator's shape (the whole tab
  /// over a line).
  final ChatListTabsPress press;

  /// The slide to a tapped tab, the pages' and the indicator's.
  final MotionSpec slide;

  /// A copy with the named parts replaced.
  ChatListFilterTabsStyle copyWith({
    double? height,
    EdgeInsets? insets,
    GlassMaterial? Function()? material,
    double? cornerRadius,
    double? clipInset,
    double? clipRadius,
    ChatListTabsBackdrop? backdrop,
    ChatListTabsSpare? spare,
    ChatListTabsInk? ink,
    double? listPadding,
    double? tabPadding,
    double? minContent,
    double? titleSize,
    FontWeight? titleWeight,
    double? indicatorHeight,
    double? indicatorRadius,
    double? indicatorInset,
    double? indicatorOpacity,
    Alignment? indicatorAlignment,
    bool? indicatorOver,
    double? counterHeight,
    double? counterGap,
    double? counterPadding,
    double? counterMinText,
    double? counterTextSize,
    ChatListTabsPress? press,
    MotionSpec? slide,
  }) => ChatListFilterTabsStyle(
    height: height ?? this.height,
    insets: insets ?? this.insets,
    material: material == null ? this.material : material(),
    cornerRadius: cornerRadius ?? this.cornerRadius,
    clipInset: clipInset ?? this.clipInset,
    clipRadius: clipRadius ?? this.clipRadius,
    backdrop: backdrop ?? this.backdrop,
    spare: spare ?? this.spare,
    ink: ink ?? this.ink,
    listPadding: listPadding ?? this.listPadding,
    tabPadding: tabPadding ?? this.tabPadding,
    minContent: minContent ?? this.minContent,
    titleSize: titleSize ?? this.titleSize,
    titleWeight: titleWeight ?? this.titleWeight,
    indicatorHeight: indicatorHeight ?? this.indicatorHeight,
    indicatorRadius: indicatorRadius ?? this.indicatorRadius,
    indicatorInset: indicatorInset ?? this.indicatorInset,
    indicatorOpacity: indicatorOpacity ?? this.indicatorOpacity,
    indicatorAlignment: indicatorAlignment ?? this.indicatorAlignment,
    indicatorOver: indicatorOver ?? this.indicatorOver,
    counterHeight: counterHeight ?? this.counterHeight,
    counterGap: counterGap ?? this.counterGap,
    counterPadding: counterPadding ?? this.counterPadding,
    counterMinText: counterMinText ?? this.counterMinText,
    counterTextSize: counterTextSize ?? this.counterTextSize,
    press: press ?? this.press,
    slide: slide ?? this.slide,
  );

  List<Object?> get _props => [
    height,
    insets,
    material,
    cornerRadius,
    clipInset,
    clipRadius,
    backdrop,
    spare,
    ink,
    listPadding,
    tabPadding,
    minContent,
    titleSize,
    titleWeight,
    indicatorHeight,
    indicatorRadius,
    indicatorInset,
    indicatorOpacity,
    indicatorAlignment,
    indicatorOver,
    counterHeight,
    counterGap,
    counterPadding,
    counterMinText,
    counterTextSize,
    press,
    slide,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatListFilterTabsStyle && listEquals(other._props, _props);

  @override
  int get hashCode => Object.hashAll(_props);
}
