import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:flutter/foundation.dart' show Listenable;
import 'package:listen/listen.dart' as listen;

/// What the user may do in the open chat.
///
/// Freed before the selection, which its protection is hooked into.
final class ChatSession$Rights {
  /// The rights the server says in [chat], a chat of [kind] where a message is
  /// held to [messageLength] code points, as they change: an attempt at what
  /// is denied is told by [feedback], and protection guards [selection].
  ChatSession$Rights(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required ChatDeliveryKind kind,
    required int messageLength,
    required ChatSession$Feedback feedback,
    required ChatSelectionController selection,
  }) {
    final slowMode = teardowns.own(
      chat.facts.map((state) => state.facts.slowMode),
      (slowMode) => slowMode.dispose(),
    );
    ChatCapabilities resolve() => chat.rights.value.resolve(
      DateTime.now(),
      kind: kind,
      messageLength: messageLength,
      slowMode: slowMode.value,
    );
    host = teardowns.own(
      ChatCapabilitiesBinding(
        chatId: chat.chatId,
        initial: resolve(),
        bulletins: feedback.bulletinSurfaces,
        strings: () => ChatDenialStrings.of(feedback.l10n),
      ),
      (host) => host.dispose(),
    );
    void take() => host.takeRights(resolve());
    for (final said in <Listenable>[chat.rights, slowMode]) {
      said.addListener(take);
      teardowns.add(() => said.removeListener(take));
    }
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
  late final ChatCapabilitiesBinding host;

  /// The chat's protection over the selection: the copy hook, the rows it
  /// takes from the menus and the bar, the desktop selection cleared on a
  /// live change, the capture block.
  late final ChatProtectionBinding protection;

  /// The stickers right, which the large-emoji gate and the pack sheets
  /// follow.
  late final listen.ValueListenable<Capability> stickers;
}
