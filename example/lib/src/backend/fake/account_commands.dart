import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatFilterWrite,
        ChatFilterWrite$Delete,
        ChatFilterWrite$Order,
        ChatFilterWrite$Pin,
        ChatFilterWrite$PinnedOrder,
        ChatFilterWrite$Save;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart'
    show ChatKind, ChatSummary, RichText;

/// The account's commands on the in-process server: its update log takes
/// each one, which goes the way of the server's other requests
/// ([ChatServerRequests]), all but a draft.
///
/// Read marks are the server's own ([chatState] does not take them): the
/// chat's messages and their read marks live there, not in the log.
final class AccountCommands$Fake implements AccountCommands {
  /// The commands of [_server]'s account over its [log].
  const AccountCommands$Fake(this._server, this.log);

  final ChatServer$Fake _server;

  /// The account's update log.
  final SyncSource$Fake log;

  @override
  Future<AccountCommandOutcome>? chatState(ChatId chatId, ChatAction action) {
    final apply = switch (action) {
      ChatAction$MarkUnread(:final unread) => () => log.setMarkedUnread(
        chatId,
        marked: unread,
      ),
      ChatAction$Mute(:final mute) => () => log.setMuted(
        chatId,
        muted: mute.mutedAt(DateTime.now()),
      ),
      ChatAction$PinChat(:final pinned) => () => log.setPinned(
        chatId,
        pinned: pinned,
      ),
      ChatAction$Archive(:final archived) => () => log.setArchived(
        chatId,
        archived: archived,
      ),
      ChatAction$DeleteChat(:final how) => () => log.deleteChat(chatId, how),
      ChatAction$PinnedOrder(:final folder, :final chats) =>
        () => log.setPinnedOrder(folder, [for (final id in chats) ChatId(id)]),
      _ => null,
    };
    return switch (apply) {
      final apply? => _answer(ChatServerRequest.chatCommand, apply),
      null => null,
    };
  }

  @override
  Future<AccountCommandOutcome> filter(ChatFilterWrite write) =>
      _answer(ChatServerRequest.filterCommand, () {
        switch (write) {
          case ChatFilterWrite$Save(:final filter):
            log.saveFilter(filter);
          case ChatFilterWrite$Delete(:final id):
            log.deleteFilter(id);
          case ChatFilterWrite$Order(:final ids):
            log.reorderFilters(ids);
          case ChatFilterWrite$Pin(:final id, :final chat, :final pinned):
            log.pinInFilter(id, ChatId.ofAccount(chat), pinned: pinned);
          case ChatFilterWrite$PinnedOrder(:final id, :final chats):
            log.reorderFilterPinned(id, chats);
        }
      });

  @override
  Future<AccountCommandOutcome> contact(
    ChatSummary chat, {
    required bool contact,
  }) async {
    if (chat.kind != ChatKind.direct) {
      return const AccountCommandOutcome.refused(
        AccountCommandOutcome.notDirect,
      );
    }
    return _answer(
      ChatServerRequest.contactCommand,
      () => log.setContact(ChatId.ofAccount(chat.chat), contact: contact),
    );
  }

  /// No request ([ChatServerRequests]): at once, with the server cut off too.
  /// The row shows the draft as the chat is left, and nothing would send one
  /// that did not get through again.
  @override
  Future<AccountCommandOutcome> draft(ChatId chatId, RichText? text) async {
    log.putDraft(chatId, text);
    return const AccountCommandOutcome.done();
  }

  Future<AccountCommandOutcome> _answer(
    ChatServerRequest request,
    void Function() apply,
  ) async {
    try {
      await _server.requests.answer(request, apply);
      return const AccountCommandOutcome.done();
    } on ChatServerUnreachable {
      return const AccountCommandOutcome.unreachable();
    } on ChatServerRefused catch (refused) {
      return AccountCommandOutcome.refused(refused.code);
    }
  }
}
