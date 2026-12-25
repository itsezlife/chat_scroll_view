import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatEmojiPolicy;
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_md/flutter_md.dart';
import 'package:flutter_md/highlight.dart';
import 'package:flutter_md/highlight/all.dart';

// One highlighter per code theme: the engine compares it by identity.
final Expando<SyntaxHighlighter> _highlighters = Expando('highlighters');

/// Phone chat clients underline links; desktop/web usually color only.
bool get _underlineLinksOnPlatform => switch (defaultTargetPlatform) {
  TargetPlatform.android || TargetPlatform.iOS => true,
  _ => false,
};

/// {@template message_markdown_theme}
/// Applies a dark [MarkdownTheme] in the chat's colours.
/// {@endtemplate}
class MessageMarkdownTheme extends StatelessWidget {
  /// {@macro message_markdown_theme}
  const MessageMarkdownTheme({required this.child, super.key});

  /// Subtree that reads [MarkdownTheme.of] or renders markdown widgets.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MarkdownTheme(data: dataOf(context), child: child);

  /// The markdown theme of the chat in the message tokens' colours.
  static MarkdownThemeData dataOf(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = MessageTokensScope.of(context).markdown;
    return MarkdownThemeData.mergeTheme(
      theme,
      highlighter: _highlighters[tokens.syntax] ??= MarkdownHighlighter(
        languages: allHighlightLanguages,
        theme: tokens.syntax,
      ),
      alertColors: <MD$AlertType, Color>{
        MD$AlertType.note: tokens.note,
        MD$AlertType.tip: tokens.tip,
        MD$AlertType.important: tokens.important,
        MD$AlertType.warning: tokens.warning,
        MD$AlertType.caution: tokens.caution,
      },
      surfaceColor: tokens.surface,
      highlightBackgroundColor: tokens.highlight,
      monospaceBackgroundColor: tokens.monospace,
      dividerColor: tokens.divider,
      linkColor: tokens.link,
      // Mobile: underline on top of [linkColor]. Desktop
      // keeps color + bold from the theme defaults without decoration.
      linkStyle: _underlineLinksOnPlatform
          ? const TextStyle(decoration: TextDecoration.underline)
          : null,
      // Mentions, usernames and hashtags are not links to the engine; the host
      // paints them in the chrome's accent, the brand colour of its palette,
      // unless the tokens name a colour.
      //
      // The spoiler dust has no field here: the engine's theme takes neither its
      // colour nor its particle ranges, so `SpoilerTokens.color` and the speed,
      // life and frame rate of `SpoilerParticleMotion` do not reach it. Only
      // whether it moves does, through `MarkdownSpoilerController.animate`.
      mentionColor:
          tokens.mention ?? ChromeThemeScope.paletteOf(context).accent,
      // A unicode emoji in a bubble is drawn at the platform's size beside a
      // custom emoji (the policy of the emoji-only body says which).
      emojiScale: ChatEmojiPolicy.forPlatform().inTextEmojiScale,
      // The chat body's theme builder makes a new painter per call; the theme
      // disposes the one it replaces.
      disposeBuiltPainters: true,
    );
  }

  /// The markdown theme of an outgoing or incoming bubble body under
  /// [context]: one instance per app theme, side and text style, as the
  /// engine keeps a body's laid-out text only while its theme is the same
  /// instance.
  static MarkdownThemeData bubbleOf(
    BuildContext context, {
    required bool outgoing,
    TextStyle? textStyle,
  }) {
    final bubble = MessageTokensScope.of(context).bubble(outgoing: outgoing);
    final style = textStyle ?? bubble.bodyStyle;
    final base = MarkdownTheme.maybeOf(context) ?? dataOf(context);
    return (_bubbleThemes[base] ??= {})[(
      style,
      bubble.link,
      bubble.mention,
    )] ??= base.copyWith(
      textStyle: style,
      linkColor: bubble.link,
      mentionColor: bubble.mention,
    );
  }

  /// The bubble themes over each app theme, one per text style, link and
  /// mention colour (so one per side of each set of tokens): the
  /// engine keeps a body's laid-out text only while its theme is the same
  /// instance, and a theme made per build laid every rebuilt or returning
  /// bubble out again.
  static final Expando<Map<(TextStyle, Color?, Color?), MarkdownThemeData>>
  _bubbleThemes = Expando('bubble themes');
}
