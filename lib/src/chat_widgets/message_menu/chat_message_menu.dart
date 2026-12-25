import 'dart:async';

import 'package:chat_scroll_view/src/chat_scroll/chat_selection_policy.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_config.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_host.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_item.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_picker.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_presentation.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_slots.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
import 'package:content_model/content_model.dart' show Reaction;
import 'package:flutter/material.dart';

export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_actions.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_appearance.dart'
    show ChatMessageMenuDefaultTransition;
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_column.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_item.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_picker.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_placement.dart'
    show ChatMessageMenuPlacement;
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_presentation.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_reactions.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_request.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_scrim.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_slots.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_frame.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_pull.dart';
export 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_theme.dart';

/// The message menu: one session over a message — reactions, actions,
/// dismiss and back — presented as a dimmed sheet or a pointer popup.
abstract final class ChatMessageMenu {
  /// The `RouteSettings.name` of the route a session is presented on.
  ///
  /// The session sits on the navigator stack, so a `NavigatorObserver` sees it
  /// as any other modal route. A host that treats modal routes as covering the
  /// chat (pausing its animations under them) tells this one apart by the
  /// name: the menu leaves the message in view.
  static const String routeName = 'chat_message_menu';

  /// Opens a message menu session over [messageRect].
  ///
  /// Completes with a [ChatMessageMenuResult] when the user chooses an
  /// action or a reaction, or with `null` on dismiss / presence abort.
  /// Completes on the tap itself — leave animation does not delay the
  /// result. The overlay is removed after the animation.
  /// Empty [reactions] omits the reaction strip.
  ///
  /// **Message menu presentation** defaults from [selectionPolicy] (or
  /// [ChatSelectionPolicy.forPlatform] when that is also omitted). Pass
  /// [presentation] to override for a single present.
  /// [ChatMessageMenuPresentation.sheet] dims the screen and leaves one hole
  /// undimmed; [ChatMessageMenuPresentation.popup] is a light pointer menu
  /// with no dim and no slot outline / lift. Presence, Escape / back,
  /// outside dismiss, and action / reaction results stay one session API.
  ///
  /// The sheet hole frames [surfaceRect] in [surfaceShape] when a surface is
  /// given — pass [ChatMessageMenuRequest.surfaceGlobal] /
  /// [ChatMessageMenuRequest.surfaceShape] so only the bubble stays bright.
  /// Without [surfaceRect] it is [messageRect] rounded by
  /// [ChatMessageMenuThemeData.holeRadius], and a surface without a shape
  /// uses that radius too. [visibleRect] clips the hole, so a message partly
  /// under host chrome does not uncover the chrome; pass
  /// [ChatMessageMenuRequest.bandGlobal]. All rects are global and read once
  /// at present. They do not affect placement, and
  /// [ChatMessageMenuPresentation.popup] ignores them.
  ///
  /// When [keepKeyboardVisible] is true, restores the previous [FocusNode]
  /// after the overlay so IME height does not change. Does not request
  /// focus if nothing was focused (IME stays hidden).
  ///
  /// When both [presence] and [isPresent] are provided, the session
  /// dismisses with `null` once [isPresent] returns false. The presenter
  /// never reads the viewport.
  ///
  /// Restyle chrome with [ChatMessageMenuThemeData] (or
  /// [ChatScrollThemeData.menu]). Replace rows or the floating column
  /// with [itemBuilder] / [reactionBuilder] / [menuBuilder] — session,
  /// presentation chrome, placement, and back stay package-owned. Give the
  /// enter / leave motion with [transitionBuilder] and the action card's
  /// surface (its fill, corners and shadow) with [surfaceBuilder].
  ///
  /// With a [pickerBuilder] the strip ends in the host's control
  /// ([expandBuilder], needed then) that opens the full picker over the menu; what is chosen there is this
  /// session's result. [chosenReactions] are the user's own of the message.
  /// [stripLayout] are the strip's measures, the presentation's own when null.
  /// [rootBuilder] lays the host's own layer (its feedback, say) around all
  /// of the session, the picker too.
  static Future<ChatMessageMenuResult?> show({
    required BuildContext context,
    required Rect messageRect,
    required List<ChatMessageMenuItem> items,
    Offset? tapGlobal,
    Rect? surfaceRect,
    ShapeBorder? surfaceShape,
    Rect? visibleRect,
    List<Reaction> reactions = const <Reaction>[],
    bool keepKeyboardVisible = true,
    Listenable? presence,
    bool Function()? isPresent,
    ChatMessageMenuPresentation? presentation,
    ChatSelectionPolicy? selectionPolicy,
    ChatMessageMenuItemBuilder? itemBuilder,
    ChatMessageMenuReactionBuilder? reactionBuilder,
    ChatMessageMenuBuilder? menuBuilder,
    ChatMessageMenuTransitionBuilder? transitionBuilder,
    ChatMessageMenuSurfaceBuilder? surfaceBuilder,
    Set<Reaction> chosenReactions = const <Reaction>{},
    ChatMessageMenuExpandBuilder? expandBuilder,
    ChatMessageMenuPickerBuilder? pickerBuilder,
    ChatMessageMenuStripLayout? stripLayout,
    Widget Function(BuildContext context, Widget session)? rootBuilder,
  }) async {
    final media = MediaQuery.of(context);
    final resolvedPresentation =
        presentation ??
        ChatMessageMenuPresentation.forPolicy(
          selectionPolicy ?? ChatSelectionPolicy.forPlatform(),
        );
    final config = ChatMessageMenuPresentConfig(
      messageRect: messageRect,
      tapGlobal: tapGlobal,
      surfaceRect: surfaceRect,
      surfaceShape: surfaceShape,
      visibleRect: visibleRect,
      items: items,
      reactions: reactions,
      keyboardHeight: media.viewInsets.bottom,
      screenSize: media.size,
      safePadding: media.viewPadding,
      presentation: resolvedPresentation,
      presence: presence,
      isPresent: isPresent,
      itemBuilder: itemBuilder,
      reactionBuilder: reactionBuilder,
      menuBuilder: menuBuilder,
      transitionBuilder: transitionBuilder,
      surfaceBuilder: surfaceBuilder,
      chosenReactions: chosenReactions,
      expandBuilder: expandBuilder,
      pickerBuilder: pickerBuilder,
      stripLayout: stripLayout,
      rootBuilder: rootBuilder,
    );

    final previousFocus = FocusManager.instance.primaryFocus;
    final result = await _showChatMessageMenuOverlay(
      context: context,
      config: config,
    );
    if (keepKeyboardVisible) {
      previousFocus?.requestFocus();
    }
    return result;
  }
}

Future<ChatMessageMenuResult?> _showChatMessageMenuOverlay({
  required BuildContext context,
  required ChatMessageMenuPresentConfig config,
}) {
  final navigator = Navigator.maybeOf(context, rootNavigator: true);
  if (navigator == null) {
    assert(false, 'ChatMessageMenu.show requires a Navigator');
    return Future<ChatMessageMenuResult?>.value();
  }

  final backDispatcher = Router.maybeOf(context)?.backButtonDispatcher;
  final completer = Completer<ChatMessageMenuResult?>();

  // A dialog route sits on the navigator stack, so system back hits this
  // session before a page [PopScope]. [requestFocus] is false so opening
  // does not steal IME focus. The hole is painted by the host, not a
  // modal barrier. The push future is not the session result — that
  // completes on tap so host work is not blocked by leave animation.
  late final RawDialogRoute<void> route;
  route = RawDialogRoute<void>(
    settings: const RouteSettings(name: ChatMessageMenu.routeName),
    requestFocus: false,
    barrierDismissible: false,
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    pageBuilder: (routeContext, _, _) => MediaQuery(
      data: MediaQuery.of(routeContext).removeViewInsets(removeBottom: true),
      child: ChatMessageMenuHost(
        config: config,
        viewInsets: MediaQuery.viewInsetsOf(routeContext),
        backButtonDispatcher: backDispatcher,
        onResult: (result) {
          if (!completer.isCompleted) completer.complete(result);
        },
        // The result completes before leave animation, so the caller may
        // already have pushed a route (e.g. a confirmation) above this one.
        // `pop()` would close that route and leave this invisible session
        // absorbing every pointer; remove exactly this route instead.
        onClosed: () {
          if (route.isActive) navigator.removeRoute(route);
        },
      ),
    ),
  );
  unawaited(
    navigator.push<void>(route).then((_) {
      if (!completer.isCompleted) completer.complete(null);
    }),
  );
  return completer.future;
}
