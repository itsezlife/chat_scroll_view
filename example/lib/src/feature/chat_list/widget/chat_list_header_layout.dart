import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_header.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where the panels of a chat list (what plays) stand in its header.
enum ChatListPanelsPlace {
  /// On a card of their own under the folder tabs, or under the search band
  /// with no tabs.
  underTabs,

  /// On the card of the folder tabs, which are its first row.
  withTabs,

  /// Under the title bar from edge to edge, over the search band: they stay
  /// while the band collapses.
  overBand,
}

/// The parts of a chat list's header under its title bar: the looks of the
/// folder tabs and of the panels, and how they stand to one another.
///
/// A value; the presets are the platforms' ([forPlatform]).
@immutable
final class ChatListHeaderForm {
  /// A form with every part given.
  const ChatListHeaderForm({
    required this.panels,
    required this.policy,
    required this.panelStyle,
    required this.tabs,
    this.tabsRise = 0,
    this.panelsRise = 0,
    this.panelsEnd = 0,
    this.panelsEndWithTabs = 0,
    this.listRise = 0,
  });

  /// The form of [platform]; [web] is the browser on any platform.
  factory ChatListHeaderForm.forPlatform(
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

  /// Two cards one under another over the rows, 6.7 apart; the rows start 6
  /// under the lowest.
  static const ChatListHeaderForm android = ChatListHeaderForm(
    panels: ChatListPanelsPlace.underTabs,
    policy: HeaderPanelPolicy.androidList,
    panelStyle: HeaderPanelStyle.androidList,
    tabs: ChatListFilterTabsStyle.android,
    tabsRise: ChatListHeaderMetrics.tabsOverlap,
    panelsRise: 7,
    panelsEnd: 14,
    panelsEndWithTabs: 7,
    listRise: 5,
  );

  /// One card of the tabs and the panels.
  static const ChatListHeaderForm iOS = ChatListHeaderForm(
    panels: ChatListPanelsPlace.withTabs,
    policy: HeaderPanelPolicy.iOSList,
    panelStyle: HeaderPanelStyle.iOSList,
    tabs: ChatListFilterTabsStyle.iOS,
    tabsRise: ChatListHeaderMetrics.tabsOverlap,
    listRise: 1,
  );

  /// Bars from edge to edge: what plays over everything, the tabs over the
  /// rows.
  static const ChatListHeaderForm desktop = ChatListHeaderForm(
    panels: ChatListPanelsPlace.overBand,
    policy: HeaderPanelPolicy.desktop,
    panelStyle: HeaderPanelStyle.desktop,
    tabs: ChatListFilterTabsStyle.desktop,
  );

  /// What plays over everything, the tabs on a plate over the rows.
  static const ChatListHeaderForm webApp = ChatListHeaderForm(
    panels: ChatListPanelsPlace.overBand,
    policy: HeaderPanelPolicy.webApp,
    panelStyle: HeaderPanelStyle.webApp,
    tabs: ChatListFilterTabsStyle.webApp,
  );

  /// Where the panels stand.
  final ChatListPanelsPlace panels;

  /// The panels' order, motion and the room around them.
  final HeaderPanelPolicy policy;

  /// The panels' card.
  final HeaderPanelStyle panelStyle;

  /// The folder tabs' look.
  final ChatListFilterTabsStyle tabs;

  /// How far what is under the band reaches up into it, with its field
  /// shown.
  final double tabsRise;

  /// How far the panels' slot reaches up into the tabs' strip.
  final double panelsRise;

  /// The room the panels' card adds to its rows' height, with no tabs.
  final double panelsEnd;

  /// The same under the tabs.
  final double panelsEndWithTabs;

  /// How far the list's rows start up into the room of what is over them.
  final double listRise;
}

/// The one layout of a chat list's header under its title bar: from how much
/// of each part is there now, where each stands and where the rows start.
///
/// Every distance is from the title bar's bottom. The parts are slots with
/// heights that move (the band by the scroll and the selection, the tabs and
/// the panels by their coming and going), so none is ever over another and
/// a part that is gone leaves no room.
@immutable
final class ChatListHeaderLayout {
  /// The layout of [form] with the band at [header]'s, the tabs' [tabs]
  /// (0 to 1) and the panels': their rows' height now, how much of their
  /// card is there, and the height of every row drawn.
  factory ChatListHeaderLayout.of(
    ChatListHeaderForm form, {
    required double bandShown,
    required double fieldOpacity,
    double listShift = 0,
    double tabs = 0,
    ({double height, double presence, double room}) panels = (
      height: 0,
      presence: 0,
      room: 0,
    ),
  }) {
    const band = ChatListHeaderMetrics.band;
    final over = form.panels == ChatListPanelsPlace.overBand;
    final own = form.panels != ChatListPanelsPlace.withTabs;
    // The tabs' own slot; on the panels' card they are a row of it.
    final strip = own ? tabs : 0.0;
    final head = over
        ? panels.height + form.policy.padding.vertical * panels.presence
        : 0.0;
    final tabsTop = head + bandShown - form.tabsRise * fieldOpacity;
    final panelsTop = over
        ? 0.0
        : tabsTop +
              (form.tabs.height - form.panelsRise) * strip +
              // The stack's own room over its card grows with the card; the
              // card's top stays, clear of the tabs, as it comes and goes.
              form.policy.padding.top * (1 - panels.presence);

    // The rows' start with [tabs] and the panels as given, the band whole.
    double rowsUnder(double tabs, double height, double presence) =>
        band +
        form.tabs.height * tabs +
        height +
        (over
            ? form.policy.padding.vertical * presence
            : lerpDouble(form.panelsEnd, form.panelsEndWithTabs, tabs)! *
                  presence) -
        form.listRise * math.max(tabs, over ? 0 : presence);

    final top = rowsUnder(strip, panels.height, panels.presence);
    final room = math.max(
      top,
      rowsUnder(
        strip > 0 ? 1 : 0,
        math.max(panels.room, panels.height),
        panels.presence > 0 ? 1 : 0,
      ),
    );

    final solid = form.tabs.backdrop == ChatListTabsBackdrop.solid;
    final (fadeSolid, fadeHeight) = switch (form.panels) {
      ChatListPanelsPlace.underTabs => () {
        final both = math.min(strip, panels.presence);
        final solid = lerpDouble(_fadeSolid, form.tabs.height, both)!;
        final all =
            (form.tabs.height - form.panelsRise) * strip +
            panels.height +
            form.panelsRise * panels.presence;
        return (solid, (all - solid).clamp(0.0, _fadeHeight));
      }(),
      ChatListPanelsPlace.withTabs => () {
        final height = math.min(panels.height, _fadeHeight);
        return (panels.height - height, height);
      }(),
      ChatListPanelsPlace.overBand => (0.0, 0.0),
    };

    return ChatListHeaderLayout._(
      bandTop: head,
      bandBottom: head + bandShown,
      tabsTop: tabsTop,
      panelsTop: panelsTop,
      shadowTop: head + bandShown + (solid ? form.tabs.height * strip : 0),
      listInset: room,
      listShift: room - top + listShift,
      fadeTop: tabsTop,
      fadeSolid: fadeSolid,
      fadeHeight: fadeHeight,
      fadeOpacity: over ? 0 : math.max(strip, panels.presence),
    );
  }

  const ChatListHeaderLayout._({
    required this.bandTop,
    required this.bandBottom,
    required this.tabsTop,
    required this.panelsTop,
    required this.shadowTop,
    required this.listInset,
    required this.listShift,
    required this.fadeTop,
    required this.fadeSolid,
    required this.fadeHeight,
    required this.fadeOpacity,
  });

  static const double _fadeSolid = 7;
  static const double _fadeHeight = 40;

  /// The search band's top, collapsed or not.
  final double bandTop;

  /// The search band's bottom as it shows now.
  final double bandBottom;

  /// The folder tabs' strip's top.
  final double tabsTop;

  /// The panels' stack's top.
  final double panelsTop;

  /// Where the header casts its shadow from.
  final double shadowTop;

  /// The room the list keeps over its first row: the header's at its
  /// largest while a part comes or goes, so the list is laid out again only
  /// at a change's start and end.
  final double listInset;

  /// How far the list stands up from its place: what [listInset] has over
  /// the header's height now, and the band's rise under a selection. The
  /// list grows by as much, so its bottom stays.
  final double listShift;

  /// The top of the fade behind the cards.
  final double fadeTop;

  /// How far down the fade holds.
  final double fadeSolid;

  /// How far under that it falls to nothing.
  final double fadeHeight;

  /// How much of the fade is there.
  final double fadeOpacity;

  /// Where the rows start now, with the list at its top.
  double get listTop => listInset - listShift;
}

/// The room a chat list keeps over its first row, for the lists under it:
/// they are built again when it is another, not as the header moves.
class ChatListHeaderRoom extends InheritedWidget {
  /// Gives [inset] to the lists in [child].
  const ChatListHeaderRoom({
    required this.inset,
    required super.child,
    super.key,
  });

  /// The room, from the title bar's bottom.
  final double inset;

  /// The room over the list at [context].
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatListHeaderRoom>()!.inset;

  @override
  bool updateShouldNotify(ChatListHeaderRoom oldWidget) =>
      oldWidget.inset != inset;
}
