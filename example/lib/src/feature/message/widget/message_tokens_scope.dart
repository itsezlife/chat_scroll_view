import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeThemeScope;
import 'package:flutter/widgets.dart';

/// Provides [tokens] to the message rows below: the one value a host passes
/// to restyle them.
///
/// Scopes nest, so one chat can look different from the app's others. With
/// none the rows take the group that suits the chrome palette
/// ([MessageTokens.fromPalette]).
class MessageTokensScope extends InheritedWidget {
  /// Styles the rows of [child] with [tokens].
  const MessageTokensScope({
    required this.tokens,
    required super.child,
    super.key,
  });

  /// What the rows draw with.
  final MessageTokens tokens;

  /// The tokens at [context]: the nearest scope's, or those of the chrome
  /// palette. As every chrome lookup, it asserts when there is neither.
  static MessageTokens of(BuildContext context) => switch (context
      .dependOnInheritedWidgetOfExactType<MessageTokensScope>()) {
    final scope? => scope.tokens,
    null => MessageTokens.fromPalette(ChromeThemeScope.paletteOf(context)),
  };

  @override
  bool updateShouldNotify(MessageTokensScope oldWidget) =>
      tokens != oldWidget.tokens;
}
