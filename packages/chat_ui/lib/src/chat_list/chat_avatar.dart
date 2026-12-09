import 'package:chat_ui/src/chat_list/chat_list_marks.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A chat's picture, built by the host over the placeholder: [placeholder]
/// is the [ChatAvatar] the list would show. [avatarVersion] changes whenever
/// the picture does; null when the chat has none.
typedef ChatAvatarBuilder =
    Widget Function(
      BuildContext context,
      String chat,
      int? avatarVersion,
      Widget placeholder,
    );

/// The placeholder picture of a chat: its initials on a top-to-bottom
/// gradient, the pair its id picks from the chat list tokens.
///
/// The initials are the title's first character and the first character of
/// its last word, when it has more than one word.
///
/// The user's own saved chat ([saved]) shows a bookmark
/// (`ChromeIconId.saved`) [savedIconSize] across on the tokens' saved
/// gradient (`savedAvatarTop` to `savedAvatarBottom`), never initials: in
/// a row, in a chat's header and in its preview alike.
class ChatAvatar extends StatelessWidget {
  /// The placeholder of [chat] titled [title], [size] across.
  const ChatAvatar({
    required this.chat,
    required this.title,
    this.size = 52,
    this.textSize = 18,
    this.saved = false,
    this.savedIconSize = rowSavedIconSize,
    super.key,
  });

  /// The bookmark of the saved chat in a list row: 28.
  static const double rowSavedIconSize = 28;

  /// The bookmark of the saved chat in a chat's header: 22.4 (the row's
  /// at 0.8).
  static const double headerSavedIconSize = 22.4;

  /// Whether the chat is the user's own saved chat.
  final bool saved;

  /// The bookmark's size when [saved].
  final double savedIconSize;

  /// The chat's id: it picks the gradient.
  final String chat;

  /// The chat's title: it gives the initials.
  final String title;

  /// The diameter.
  final double size;

  /// The initials' font size.
  final double textSize;

  /// The initials of [title]: up to two characters.
  static String initialsOf(String title) {
    final words = title.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return '';
    final first = words.first.characters.first;
    if (words.length == 1) return first.toUpperCase();
    return '${first.toUpperCase()}${words.last.characters.first.toUpperCase()}';
  }

  /// A hash of [chat] that is the same on every run and platform, unlike
  /// `String.hashCode`: a chat keeps its colour.
  static int stableHash(String chat) {
    var hash = 0x811C9DC5;
    for (final unit in chat.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7FFFFFFF;
    }
    return hash;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    final (top, bottom) = saved
        ? (tokens.savedAvatarTop, tokens.savedAvatarBottom)
        : tokens.avatarOf(stableHash(chat));
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom],
          ),
        ),
        child: Center(
          child: saved
              ? ChromeIcon(
                  ChromeIconId.saved,
                  size: savedIconSize,
                  color: tokens.onAvatar,
                )
              : Text(
                  initialsOf(title),
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: ChromeTypography.of(context).copyWith(
                    fontSize: textSize,
                    fontWeight: FontWeight.w500,
                    color: tokens.onAvatar,
                    height: 1,
                  ),
                ),
        ),
      ),
    );
  }
}

/// The check a selected row shows over its avatar's corner.
class ChatListSelectedCheck extends StatelessWidget {
  /// [child] with the check while [selected].
  const ChatListSelectedCheck({
    required this.selected,
    required this.child,
    super.key,
  });

  /// Whether the check shows.
  final bool selected;

  /// The avatar.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: child),
        // Built only while selected, so a row's marks are its own.
        if (selected)
          PositionedDirectional(
            end: -2,
            bottom: -2,
            width: 22,
            height: 22,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tokens.badge,
                  border: Border.all(color: tokens.background, width: 2),
                ),
                child: Center(
                  child: ChatListMark(
                    ChatListMarkKind.sent,
                    color: tokens.onBadge,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
