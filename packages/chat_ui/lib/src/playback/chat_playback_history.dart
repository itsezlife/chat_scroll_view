import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDataSource, IChatMessage;
import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:content_model/content_model.dart' show SyncChatChanges;
import 'package:flutter/foundation.dart' show VoidCallback;

/// Reads what a chat's messages have to play: the voices, round videos and
/// music of [message], in its order.
typedef ChatPlaybackEntriesOf =
    List<ChatPlaybackEntry> Function(IChatMessage message);

/// Opens the chat's history for a player.
typedef ChatPlaybackHistoryOpener = ChatPlaybackHistory Function();

/// Hears the account's changes of one chat until the function it gets back is
/// called.
typedef ChatChangesFollow =
    VoidCallback Function(void Function(SyncChatChanges changes) listener);

/// A chat's history as a playing queue holds it: open for as long as something
/// plays from it, whatever screen shows the chat.
///
/// The host opens one with a data source that no screen disposes: one of its
/// own, or a shared one it keeps while someone holds it.
final class ChatPlaybackHistory {
  /// A history read from [source]; [onClose] lets go of it.
  const ChatPlaybackHistory({
    required this.source,
    required this.onClose,
    this.follow,
  });

  /// The messages. It lives until [onClose].
  final ChatDataSource source;

  /// The queue needs the history no more.
  final VoidCallback onClose;

  /// How the changes of the account reach the queue (a sync engine's
  /// `followChat` of this chat): messages that came, went or were opened on
  /// any device. Null for a [source] that tells them all itself, as mutations.
  final ChatChangesFollow? follow;
}
