import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/demo_update_log.dart';
import 'package:content_model/content_model.dart' show ChatKind, ChatSummary;

/// The server side of the user's contacts: adds the other user of a direct
/// chat to them, or takes them out. The answer comes back through the
/// account's log, as each direct chat's summary with its contact flag
/// (`ChatSummary.contact`), which is what the folders that include
/// contacts or non-contacts read.
abstract interface class ContactWriter {
  /// Makes [chat]'s other user a contact ([contact]) or not; answers
  /// whether the server took it.
  Future<bool> setContact(ChatSummary chat, {required bool contact});
}

/// The in-process demo server's side: the account's update log
/// ([DemoUpdateLog.setContact]), refused while [cut] says the server
/// cannot be reached.
final class DemoLogContactWriter implements ContactWriter {
  /// A writer over [log].
  const DemoLogContactWriter(
    this.log, {
    required this.cut,
    this.latency = const Duration(milliseconds: 300),
  });

  /// The account's update log.
  final DemoUpdateLog log;

  /// Whether the server cannot be reached now.
  final bool Function() cut;

  /// How long a call takes.
  final Duration latency;

  @override
  Future<bool> setContact(ChatSummary chat, {required bool contact}) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (cut() || chat.kind != ChatKind.direct) return false;
    log.setContact(chat.chat.value, contact: contact);
    return true;
  }
}

/// The backend's side: `add_contact(p_user_id)` and
/// `remove_contact(p_user_id)` as the signed-in user, by the direct chat's
/// other user ([ChatSummary.peer]).
final class BackendContactWriter implements ContactWriter {
  /// A writer calling [transport].
  const BackendContactWriter(this.transport);

  /// The signed-in user's calls.
  final BackendTransport transport;

  @override
  Future<bool> setContact(ChatSummary chat, {required bool contact}) async {
    final peer = chat.peer;
    if (peer == null) return false;
    try {
      await transport.rpc(contact ? 'add_contact' : 'remove_contact', {
        'p_user_id': peer.value,
      });
      return true;
    } on BackendUnreachable {
      return false;
    } on BackendRefused {
      return false;
    }
  }
}
