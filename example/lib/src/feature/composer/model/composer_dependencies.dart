import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable, immutable;

/// What a chat's composer takes from the app: the same for every chat, and
/// left as it was found when the chat closes.
@immutable
final class ComposerDependencies {
  /// The composer's dependencies.
  const ComposerDependencies({
    required this.panel,
    required this.mentions,
    required this.clipboard,
    this.reachable,
  });

  /// What the panel lists, and the sizes it is remembered at.
  final PanelContent panel;

  /// Who and what the text may name.
  final MentionDirectory mentions;

  /// The clipboard every copy and paste goes through.
  final RichClipboard clipboard;

  /// Whether the server can be reached: when it is again, what it was not
  /// reached for is asked once more. Null says nothing of it.
  final ValueListenable<bool>? reachable;
}
