import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:listen/listen.dart' as listen;

/// What the user may do in the open chat.
///
/// Freed before the selection, which its protection is hooked into.
final class ChatSession$Rights {
  /// The rights of [host] over [chat]'s messages: protection guards
  /// [selection].
  ChatSession$Rights(
    TeardownStack teardowns, {
    required this.host,
    required OpenedChat chat,
    required ChatSelectionController selection,
  }) {
    protection = teardowns.own(
      ChatProtectionBinding(
        chatId: chat.chatId,
        capabilities: host.capabilities,
        feedback: host.feedback,
        selection: selection,
        messageProtected: (id) =>
            chat.source.getMessage(id)?.isProtected ?? false,
        selfDestructs: (id) =>
            chat.source.getMessage(id)?.selfDestructs ?? false,
      ),
      (protection) => protection.dispose(),
    );
    stickers = host.capabilities.select((c) => c.sending.stickers);
  }

  /// The chat's capabilities: the one signal the composer, the picker, the
  /// large-emoji gate and the Logs screen read, with the denial feedback that
  /// shows an attempt as a bulletin.
  final ChatCapabilitiesBinding host;

  /// The chat's protection over the selection: the copy hook, the rows it
  /// takes from the menus and the bar, the desktop selection cleared on a
  /// live change, the capture block.
  late final ChatProtectionBinding protection;

  /// The stickers right, which the large-emoji gate and the pack sheets
  /// follow.
  late final listen.ValueListenable<Capability> stickers;
}
