import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:content_model/content_model.dart' show MediaItem;
import 'package:listen/listen.dart' as listen;
import 'package:message_media/message_media.dart' show MediaItemAction;

/// What the user may do in the open chat.
///
/// Freed before the selection, which its protection is hooked into.
final class ChatSession$Rights {
  /// The rights in [chat], [initial] as it opens: an attempt at what is
  /// denied is told by [feedback], and protection guards [selection].
  ChatSession$Rights(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required ChatCapabilities initial,
    required ChatSession$Feedback feedback,
    required ChatSelectionController selection,
  }) : _chat = chat {
    host = teardowns.own(
      ChatCapabilitiesHost(
        chatId: chat.chatId,
        initial: initial,
        bulletins: feedback.bulletinSurfaces,
        strings: () => ChatDenialStrings.of(feedback.l10n),
      ),
      (host) => host.dispose(),
    );
    protection = teardowns.own(
      ChatProtectionHost(
        chatId: chat.chatId,
        capabilities: host.capabilities,
        feedback: host.feedback,
        selection: selection,
        messageProtected: isProtected,
      ),
      (protection) => protection.dispose(),
    );
    stickers = host.capabilities.select((c) => c.sending.stickers);
  }

  final OpenedChat _chat;

  /// The chat's capabilities: the one signal the composer, the picker, the
  /// large-emoji gate and the Logs screen read, with the denial feedback that
  /// shows an attempt as a bulletin.
  late final ChatCapabilitiesHost host;

  /// The chat's protection over the selection: the copy hook, the rows it
  /// takes from the menus and the bar, the desktop selection cleared on a
  /// live change, the capture block.
  late final ChatProtectionHost protection;

  /// The stickers right, which the large-emoji gate and the pack sheets
  /// follow.
  late final listen.ValueListenable<Capability> stickers;

  /// Whether the message [messageId] is protected on its own.
  bool isProtected(int messageId) =>
      _chat.source.getMessage(messageId)?.isProtected ?? false;

  /// The per-item actions protection allows on [item] of the message
  /// [messageId].
  Set<MediaItemAction> itemActionsOf(int messageId, MediaItem item) =>
      MediaItemAction.allowedItemActions(
        item,
        protection: host.value.protection,
        messageProtected: isProtected(messageId),
      );

  /// Whether the chat's protection forbids forwarding the message
  /// [messageId].
  bool forwardDeniedOf(int messageId) => host.value.protection
      .forMessage(messageProtected: isProtected(messageId))
      .contains(ProtectionFlags.forward);
}
