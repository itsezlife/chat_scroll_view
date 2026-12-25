import 'package:chat_scroll_view_example/src/feature/message/widget/document_embed.dart'
    show DocumentRowStyle;
import 'package:chrome_foundation/chrome_foundation.dart' show ComposerTokens;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show MediaStageStyle;

/// What an open chat takes from where it is shown: the window, the theme and
/// whether it is a preview, resolved by its scope and given again each time
/// one of them changes.
@immutable
final class ChatSessionEnvironment {
  /// The chat's surroundings now.
  const ChatSessionEnvironment({
    required this.size,
    required this.safeTop,
    required this.safeBottom,
    required this.previewing,
    required this.composer,
    required this.documentStyle,
    required this.stages,
    required this.spoilersMove,
  });

  /// The window.
  final Size size;

  /// The window's top safe area, which a preview's card is below.
  final double safeTop;

  /// The window's bottom safe area.
  final double safeBottom;

  /// Whether the chat is a card over the chat list: nothing is typed into it
  /// and no message of it is selected.
  final bool previewing;

  /// The composer's part of the theme.
  final ComposerTokens composer;

  /// How the chat's document rows are set, over the chrome's text root.
  final DocumentRowStyle documentStyle;

  /// How the chat's embeds draw an outline preview.
  final MediaStageStyle stages;

  /// Whether the dust over a spoiler moves; still under reduced motion.
  final bool spoilersMove;
}
