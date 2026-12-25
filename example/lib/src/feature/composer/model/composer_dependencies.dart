import 'package:chat_scroll_view_example/src/feature/composer/data/mention_directory.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show immutable;

/// What a chat's composer takes from the app: the same for every chat, and
/// left as it was found when the chat closes.
@immutable
final class ComposerDependencies {
  /// The composer's dependencies.
  const ComposerDependencies({
    required this.panel,
    required this.mentions,
    required this.clipboard,
  });

  /// What the panel lists, and the sizes it is remembered at.
  final PanelContent panel;

  /// Who and what the text may name.
  final MentionDirectory mentions;

  /// The clipboard every copy and paste goes through.
  final RichClipboard clipboard;
}
