import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/foundation.dart';

/// The replies given from notifications, sent with no chat on screen.
///
/// A send needs the chat's messages (its row goes under the newest of them),
/// which only an open reads. A chat opened this run has them; any other is
/// opened here as its screen would open it, less the screen, and keeps what
/// was read for when it is shown.
final class NoticeReplies {
  /// Replies in the chats of [chats], through [outbox]. [kindOf] answers the
  /// class of a conversation, which the marks of the user's messages follow.
  const NoticeReplies({
    required ChatRepository chats,
    required AppOutbox outbox,
    required ChatDeliveryKind Function(CachedChatId chat) kindOf,
  }) : _chats = chats,
       _outbox = outbox,
       _kindOf = kindOf;

  final ChatRepository _chats;
  final AppOutbox _outbox;
  final ChatDeliveryKind Function(CachedChatId chat) _kindOf;

  /// Sends [text] to [chat]. A chat whose messages cannot be read sends
  /// nothing: the failure is reported to the framework, as nothing of the
  /// chat is there to show it on.
  Future<void> send(CachedChatId chat, String text) async {
    final id = ChatId.ofAccount(chat);
    try {
      if (_outbox.chat(id).bindingOrNull == null) {
        await _chats.open(id, kind: _kindOf(chat));
      }
      _outbox.chat(id).sendText(text);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'chat_scroll_view_example',
          context: ErrorDescription('while sending a reply from a notice'),
        ),
      );
    }
  }
}
