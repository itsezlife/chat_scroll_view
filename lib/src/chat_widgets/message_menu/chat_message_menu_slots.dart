import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_item.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_presentation.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
import 'package:content_model/content_model.dart' show Reaction;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// Builds one action row. [onSelect] is null when the item is disabled.
///
/// Dividers and custom rows are not passed here.
typedef ChatMessageMenuItemBuilder =
    Widget Function(
      BuildContext context,
      ChatMessageMenuAction item,
      VoidCallback? onSelect,
    );

/// Builds one reaction slot; [onSelect] chooses [reaction]. The strip
/// measures the slot built and drops a press that comes too soon after
/// another.
typedef ChatMessageMenuReactionBuilder =
    Widget Function(
      BuildContext context,
      Reaction reaction,
      VoidCallback onSelect,
    );

/// Chooses a reaction of the strip; [slot] is where its slot is on the
/// screen.
typedef ChatMessageMenuReactionSelect =
    void Function(Reaction reaction, Rect slot);

/// Builds the last slot of a strip that expands: a control that calls
/// [ChatMessageMenuExpandSlot.onExpand]. The package draws none of its own.
typedef ChatMessageMenuExpandBuilder =
    Widget Function(BuildContext context, ChatMessageMenuExpandSlot slot);

/// What a [ChatMessageMenuExpandBuilder] builds from.
@immutable
final class ChatMessageMenuExpandSlot {
  /// A slot.
  const ChatMessageMenuExpandSlot({
    required this.layout,
    required this.pull,
    required this.onExpand,
  });

  /// The strip's measures: the control fills a slot of them.
  final ChatMessageMenuStripLayout layout;

  /// How far the strip is pulled towards opening, 1 the way it takes and a
  /// little more past it. A phone's disc grows in height with it.
  final ValueListenable<double> pull;

  /// Opens the picker.
  final VoidCallback onExpand;

  /// The [icon] on a phone's disc of [color], following [pull]; the bare icon
  /// in a pointer's strip.
  Widget framed({required Widget icon, required Color color}) =>
      switch ((layout.controlDisc, layout.pull)) {
        (final disc?, final how) => ValueListenableBuilder(
          valueListenable: pull,
          child: Center(child: icon),
          builder: (context, pull, icon) {
            final grown = how?.grownBy(pull) ?? 0;
            // The disc grows with the strip, past the slot.
            return SizedBox.fromSize(
              size: layout.slot,
              child: OverflowBox(
                minWidth: 0,
                minHeight: 0,
                maxHeight: double.infinity,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: color,
                    shape: const StadiumBorder(),
                  ),
                  child: SizedBox(
                    width: disc,
                    height: disc + grown * 2,
                    child: Transform.translate(
                      offset: Offset(0, grown),
                      child: icon,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        (null, _) => SizedBox.fromSize(
          size: layout.slot,
          child: Center(child: icon),
        ),
      };
}

/// Builds the floating chrome (reactions + actions).
///
/// Scrim, placement, enter/leave, back, and presence stay package-owned.
/// Reuse [ChatMessageMenuSlots.reactionStrip] and
/// [ChatMessageMenuSlots.actionList] to keep the defaults.
typedef ChatMessageMenuBuilder =
    Widget Function(BuildContext context, ChatMessageMenuSlots slots);

/// Draws a surface of the menu around [child]: its fill, corners and shadow,
/// in place of the package's (a host's glass, say). The action card and the
/// reaction strip both take it, so they read as one material; [surface] says
/// which it is and its corner radius. The builder clips [child] to that
/// shape; its press feedback stays inside it. The card's width rules
/// (`ChatMessageMenuCard`) still apply around the surface.
///
/// The builder fades it too: it draws the surface and [child] as opaque as
/// [ChatMessageMenuSurface.shown] says, on every frame of it. The menu puts no
/// opacity over a surface of a host's, since a glass under one loses what is
/// behind it.
typedef ChatMessageMenuSurfaceBuilder =
    Widget Function(
      BuildContext context,
      ChatMessageMenuSurface surface,
      Widget child,
    );

/// Which surface of the menu a [ChatMessageMenuSurfaceBuilder] draws.
@immutable
sealed class ChatMessageMenuSurface {
  const ChatMessageMenuSurface._(this.cornerRadius, this.shown);

  /// The action card, of [cornerRadius]
  /// (`ChatMessageMenuThemeData.cardRadius`).
  const factory ChatMessageMenuSurface.card({
    required double cornerRadius,
    ValueListenable<double> shown,
  }) = ChatMessageMenuSurface$Card;

  /// The reaction strip, of [cornerRadius] (half its height unless
  /// `ChatMessageMenuThemeData.reactionsRadius` says otherwise).
  const factory ChatMessageMenuSurface.reactions({
    required double cornerRadius,
    ValueListenable<double> shown,
  }) = ChatMessageMenuSurface$Reactions;

  /// The surface's corner radius.
  final double cornerRadius;

  /// How opaque the surface is with what is in it: 1, less as a full picker
  /// takes the menu's place.
  final ValueListenable<double> shown;

  static const ValueListenable<double> _whole = AlwaysStoppedAnimation(1);
}

/// [ChatMessageMenuSurface.card].
final class ChatMessageMenuSurface$Card extends ChatMessageMenuSurface {
  /// The card.
  const ChatMessageMenuSurface$Card({
    required double cornerRadius,
    ValueListenable<double> shown = ChatMessageMenuSurface._whole,
  }) : super._(cornerRadius, shown);
}

/// [ChatMessageMenuSurface.reactions].
final class ChatMessageMenuSurface$Reactions extends ChatMessageMenuSurface {
  /// The strip.
  const ChatMessageMenuSurface$Reactions({
    required double cornerRadius,
    ValueListenable<double> shown = ChatMessageMenuSurface._whole,
  }) : super._(cornerRadius, shown);
}

/// How opaque the menu's surfaces are, for the cards of a host's menu builder
/// as for the menu's own.
class ChatMessageMenuFade extends InheritedWidget {
  /// Says [shown] to the surfaces in [child].
  const ChatMessageMenuFade({
    required this.shown,
    required super.child,
    super.key,
  });

  /// The opacity, from 0 to 1.
  final ValueListenable<double> shown;

  /// The opacity of the surfaces around [context]; 1 outside a menu.
  static ValueListenable<double> of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ChatMessageMenuFade>()
          ?.shown ??
      ChatMessageMenuSurface._whole;

  @override
  bool updateShouldNotify(ChatMessageMenuFade oldWidget) =>
      !identical(oldWidget.shown, shown);
}

/// Plays the menu's enter and leave on [menu].
///
/// The builder shows [menu] when [ChatMessageMenuTransition.visible] is true,
/// and when it turns false plays the leave and then calls
/// [ChatMessageMenuTransition.onHidden], once; the session removes the menu
/// from there. Scrim, placement, back and presence stay package-owned.
typedef ChatMessageMenuTransitionBuilder =
    Widget Function(
      BuildContext context,
      ChatMessageMenuTransition transition,
      Widget menu,
    );

/// What a [ChatMessageMenuTransitionBuilder] plays.
@immutable
final class ChatMessageMenuTransition {
  /// A transition.
  const ChatMessageMenuTransition({
    required this.visible,
    required this.onHidden,
    required this.presentation,
    required this.origin,
    required this.rows,
    this.hasReactions = false,
  });

  /// Whether the menu is up; false once the session is closing.
  final bool visible;

  /// Called by the builder once the leave is over.
  final VoidCallback onHidden;

  /// How the menu is presented.
  final ChatMessageMenuPresentation presentation;

  /// Where the menu is anchored: the corner at the pointer for a popup; for a
  /// sheet, which hangs to the left of the press, its right corner on the side
  /// facing the message (the bottom when the menu sits above the message).
  final Alignment origin;

  /// How many action rows the menu has.
  final int rows;

  /// Whether the menu shows a reaction strip above its actions.
  final bool hasReactions;
}

/// Default chrome pieces and the data they were built from.
@immutable
final class ChatMessageMenuSlots {
  /// Creates a slot bundle.
  const ChatMessageMenuSlots({
    required this.items,
    required this.reactions,
    required this.onSelectItem,
    required this.onSelectReaction,
    required this.actionList,
    required this.reactionStrip,
    this.stripLayout = ChatMessageMenuStripLayout.sheet,
  });

  /// Host action rows for this session.
  final List<ChatMessageMenuItem> items;

  /// The host's reactions. Empty omits the default strip.
  final List<Reaction> reactions;

  /// Completes the session with [ChatMessageMenuResult.item].
  final ValueChanged<String> onSelectItem;

  /// Completes the session with [ChatMessageMenuResult.reaction].
  final ChatMessageMenuReactionSelect onSelectReaction;

  /// Default action card (already using [ChatMessageMenuItemBuilder] if set).
  final Widget actionList;

  /// Default reaction pill, or [SizedBox.shrink] when [reactions] is empty.
  final Widget reactionStrip;

  /// The strip's measures, and how it sits against the action card.
  final ChatMessageMenuStripLayout stripLayout;
}
