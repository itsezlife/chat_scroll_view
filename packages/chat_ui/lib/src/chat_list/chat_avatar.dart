import 'package:chat_ui/src/chat_list/chat_identity_scope.dart';
import 'package:chat_ui/src/chat_list/chat_list_marks.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/widgets.dart';

/// A chat's picture, built by the host over the placeholder: [placeholder]
/// is the [ChatAvatar] drawn without a picture. [avatarVersion] changes whenever
/// the picture does; null when the chat has none.
typedef ChatAvatarBuilder =
    Widget Function(
      BuildContext context,
      String chat,
      int? avatarVersion,
      Widget placeholder,
    );

/// A chat's picture, the one every surface that shows a chat draws: its
/// list row, its header, its preview, a question about it, a picker.
///
/// The placeholder is the chat's initials on a top-to-bottom gradient, the
/// pair its id picks from the chat list tokens. The initials are the
/// title's first character and the first character of its last word, when
/// it has more than one word. The host's picture ([ChatIdentityScope]'s
/// `avatarBuilder`, with [avatarVersion]) is drawn over the placeholder.
///
/// The user's own saved chat shows a bookmark (`ChromeIconId.saved`)
/// [savedIconSize] across on the tokens' saved gradient
/// (`savedAvatarTop` to `savedAvatarBottom`), never initials or a picture.
/// Which chat that is comes from [saved] when given, else from the
/// [ChatIdentityScope] above: a surface names the chat, never decides on
/// its own whether it is the saved one.
class ChatAvatar extends StatelessWidget {
  /// The picture of [chat] titled [title], [size] across.
  const ChatAvatar({
    required this.chat,
    required this.title,
    this.size = 52,
    this.textSize = 18,
    this.saved,
    this.savedIconSize = rowSavedIconSize,
    this.avatarVersion,
    this.picture = true,
    super.key,
  });

  /// The bookmark of the saved chat in a list row: 28.
  static const double rowSavedIconSize = 28;

  /// The bookmark of the saved chat in a chat's header: 22.4 (the row's
  /// at 0.8).
  static const double headerSavedIconSize = 22.4;

  /// The bookmark of the saved chat in an alert's 30 square: 16.8 (the
  /// row's at 0.6).
  static const double alertSavedIconSize = 16.8;

  /// Whether the chat is the user's own saved chat; null asks the
  /// [ChatIdentityScope] above (none: not saved).
  final bool? saved;

  /// The bookmark's size when the chat is the saved one.
  final double savedIconSize;

  /// The chat's id: it picks the gradient.
  final String chat;

  /// The chat's title: it gives the initials.
  final String title;

  /// The diameter.
  final double size;

  /// The initials' font size.
  final double textSize;

  /// Changes whenever the chat's picture changes; null when it has none.
  final int? avatarVersion;

  /// Whether the host's picture ([ChatIdentityScope.avatarBuilder]) is
  /// drawn over the placeholder. False for the placeholder alone: what a
  /// [ChatAvatarBuilder] is handed, so a picture is never drawn twice.
  final bool picture;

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
    final scope = ChatIdentityScope.maybeOf(context);
    final saved = this.saved ?? scope?.isSaved(CachedChatId(chat)) ?? false;
    if (picture && !saved) {
      if (scope?.avatarBuilder case final build?) {
        return build(
          context,
          chat,
          avatarVersion,
          ChatAvatar(
            chat: chat,
            title: title,
            size: size,
            textSize: textSize,
            saved: false,
            picture: false,
          ),
        );
      }
    }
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
