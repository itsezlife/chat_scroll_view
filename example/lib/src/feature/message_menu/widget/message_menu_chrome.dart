import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_look.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_contains_emoji_button.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_pointer_row.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_row.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_strip_enter.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// How the message menu looks and moves in the app's chrome, per platform
/// family: the builders the host hands `ChatMessageMenu.show`.
///
/// On a phone (Android and iOS alike) a sheet menu takes the chrome's own rows
/// ([MessageMenuRow]) on the message menu glass ([GlassMaterial.menu]), its
/// reaction strip on the same glass coming in on its own
/// ([MessageMenuStripEnter]); the menu pops up from its bottom right corner
/// (it hangs left of the press). On a desktop a popup takes the pointer menu's
/// rows with icons ([MessageMenuPointerRow]) on its solid card
/// ([desktopSurface]), and grows from the corner at the pointer. Elsewhere the
/// rows and the card are the package's and a sheet plays the platform's appear
/// motion.
@immutable
final class MessageMenuChrome {
  /// The chrome of a menu of [presentation] in [look].
  const MessageMenuChrome({required this.look, required this.presentation});

  /// The app's chrome on this platform, for a menu of the family
  /// [selectionPolicy] is of.
  factory MessageMenuChrome.current(ChatSelectionPolicy selectionPolicy) {
    final platform = AppPlatformPolicy.current();
    return MessageMenuChrome(
      look: platform.messageMenuLook,
      presentation: platform.messageMenuPresentationFor(selectionPolicy),
    );
  }

  /// The platform's chrome.
  final MessageMenuLook look;

  /// How the menu is presented.
  final ChatMessageMenuPresentation presentation;

  /// Whether the menu takes the Android chrome: a sheet, on both phones.
  bool get isAndroidSheet =>
      presentation == ChatMessageMenuPresentation.sheet &&
      look == MessageMenuLook.android;

  /// Whether the menu takes the desktop chrome.
  bool get isDesktopPopup =>
      presentation == ChatMessageMenuPresentation.popup &&
      look == MessageMenuLook.desktop;

  /// The menu's rows, or null for the package's.
  ChatMessageMenuItemBuilder? get itemBuilder => switch (this) {
    _ when isAndroidSheet => (context, item, onSelect) => MessageMenuRow(
      item: item,
      onTap: onSelect,
    ),
    _ when isDesktopPopup => (context, item, onSelect) => MessageMenuPointerRow(
      item: item,
      onTap: onSelect,
    ),
    _ => null,
  };

  /// The action card's surface, or null for the package's.
  ChatMessageMenuSurfaceBuilder? get surfaceBuilder => switch (this) {
    _ when isAndroidSheet => surface,
    _ when isDesktopPopup => desktopSurface,
    _ => null,
  };

  /// Where the contains-emoji entry stands: in the Android menu's own card,
  /// under a gap band, and in the desktop menu's, under a separator; else a
  /// card of its own under the menu.
  MessageContainsEmojiLook get emojiPacksLook => switch (this) {
    _ when isAndroidSheet => MessageContainsEmojiLook.androidRow,
    _ when isDesktopPopup => MessageContainsEmojiLook.pointerRow,
    _ => MessageContainsEmojiLook.card,
  };

  /// The message menu glass around [child]: the action card's rows, or the
  /// reaction strip, which comes in on its own ([MessageMenuStripEnter]).
  static Widget surface(
    BuildContext context,
    ChatMessageMenuSurface surface,
    Widget child,
  ) {
    final glass = ValueListenableBuilder(
      valueListenable: surface.shown,
      child: child,
      builder: (context, shown, child) => GlassSurface(
        material: GlassMaterial.menu,
        cornerRadius: surface.cornerRadius,
        opacity: shown,
        child: child!,
      ),
    );
    return switch (surface) {
      ChatMessageMenuSurface$Card() => glass,
      ChatMessageMenuSurface$Reactions() => MessageMenuStripEnter(child: glass),
    };
  }

  /// The desktop card around [child]: the pointer menu's background and
  /// corners ([PointerMenuMetrics.cornerRadius], whatever [surface] says), and the padding above and below the rows of a menu with icons
  /// ([MessageMenuPointerRow.menuPadding]). Its shadow is drawn by the
  /// appear motion under its frame ([desktopShadowsOf]).
  static Widget desktopSurface(
    BuildContext context,
    ChatMessageMenuSurface surface,
    Widget child,
  ) {
    final tokens = ChromeThemeScope.pointerMenuOf(context);
    return ClipRRect(
      borderRadius: const BorderRadius.all(PointerMenuMetrics.cornerRadius),
      child: ColoredBox(
        color: tokens.background,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: MessageMenuPointerRow.menuPadding,
          ),
          child: child,
        ),
      ),
    );
  }

  /// The pointer menu's shadow in [tokens]: its colour at
  /// [PointerMenuMetrics.shadowOpacity], blurred by
  /// [PointerMenuMetrics.shadowBlur] (a sigma of half of it), moved by
  /// [PointerMenuMetrics.shadowOffset].
  static List<BoxShadow> desktopShadowsOf(PointerMenuTokens tokens) => [
    BoxShadow(
      color: tokens.shadow.withValues(
        alpha: tokens.shadow.a * PointerMenuMetrics.shadowOpacity,
      ),
      // A blur radius r is a sigma of 0.57735 r + 0.5.
      blurRadius: (PointerMenuMetrics.shadowBlur / 2 - 0.5) / 0.57735,
      offset: PointerMenuMetrics.shadowOffset,
    ),
  ];

  /// The menu's enter and leave.
  Widget transition(
    BuildContext context,
    ChatMessageMenuTransition transition,
    Widget menu,
  ) {
    final android = isAndroidSheet;
    final desktop = isDesktopPopup;
    final tokens = desktop ? ChromeThemeScope.pointerMenuOf(context) : null;
    return ChromeAppear(
      visible: transition.visible,
      onHidden: transition.onHidden,
      motion: switch (presentation) {
        ChatMessageMenuPresentation.popup => const AppearMotion.grow(),
        _ when android => const AppearMotion.zoom(),
        ChatMessageMenuPresentation.sheet => null,
      },
      origin: android ? Alignment.bottomRight : transition.origin,
      rows: transition.rows,
      borderRadius: desktop
          ? const BorderRadius.all(PointerMenuMetrics.cornerRadius)
          : BorderRadius.zero,
      revealColor: tokens?.background,
      shadows: switch (tokens) {
        final tokens? => desktopShadowsOf(tokens),
        null => const <BoxShadow>[],
      },
      child: menu,
    );
  }
}
