import 'package:attach_model/attach_model.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/library_actions.dart';
import 'package:content_model/content_model.dart' show MediaItemId, PastedMedia;
import 'package:flutter/widgets.dart' show Rect;
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// What a composer, its panel and its attach sheet do in their chat, each
/// answering what it came to.
abstract interface class ComposerCommands {
  /// The commands on the user's packs and lists.
  LibraryActions get library;

  /// Sends what the composer produced.
  Future<ChatActionOutcome> sendComposed(ChatOutgoingMessage message);

  /// Sends the attach sheet's plan, [sends]; completes once the last message
  /// is in.
  ///
  /// The items not in [prepared] are prepared from [sources] in their own
  /// jobs; [origins] are where the picker showed each item.
  Future<ChatActionOutcome> sendPlanned(
    List<PlannedSend> sends, {
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  });

  /// Sends [media] pasted into the composer.
  ChatActionOutcome sendPasted(List<PastedMedia> media);

  /// Saves the edit of the message [messageId]: its text becomes [body], its
  /// items named by [spoilers] go behind one or come from behind it.
  Future<ChatActionOutcome> edit(
    int messageId,
    String body, {
    Map<MediaItemId, bool> spoilers = const {},
  });
}
