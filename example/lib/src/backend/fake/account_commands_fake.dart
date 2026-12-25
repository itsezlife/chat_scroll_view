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
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart'
    show ChatKind, ChatSummary, RichText;

/// The account's commands on the in-process server: its update log takes
/// each one, and nothing but a draft and the reactions seen gets through while [cut] says the server
/// cannot be reached.
///
/// Read marks are the server's own ([chatState] does not take them): the
/// chat's messages and their read marks live there, not in the log.
final class AccountCommands$Fake implements AccountCommands {
  /// Commands over [log], each kind as long on its way as its latency says,
  /// so what waits for an answer shows.
  const AccountCommands$Fake(
    this.log, {
    required this.cut,
    this.stateLatency = const Duration(milliseconds: 700),
    this.filterLatency = const Duration(milliseconds: 400),
    this.contactLatency = const Duration(milliseconds: 300),
  });

  /// The account's update log.
  final SyncSource$Fake log;

  /// Whether the server cannot be reached now.
  final bool Function() cut;

  /// How long a [chatState] takes.
  final Duration stateLatency;

  /// How long a [filter] takes.
  final Duration filterLatency;

  /// How long a [contact] takes.
  final Duration contactLatency;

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
    return apply == null ? null : _answer(stateLatency, apply);
  }

  @override
  Future<AccountCommandOutcome> filter(ChatFilterWrite write) =>
      _answer(filterLatency, () {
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
      contactLatency,
      () => log.setContact(ChatId.ofAccount(chat.chat), contact: contact),
    );
  }

  /// At once and while [cut] too: the row shows the draft as the chat is
  /// left, and nothing would send one that did not get through again.
  @override
  Future<AccountCommandOutcome> draft(ChatId chatId, RichText? text) async {
    log.putDraft(chatId, text);
    return const AccountCommandOutcome.done();
  }

  /// At once and while [cut] too, as a [draft].
  @override
  Future<AccountCommandOutcome> reactionsSeen(ChatId chatId) async {
    log.readReactions(chatId);
    return const AccountCommandOutcome.done();
  }

  // The server may go away while the call is out: nothing is applied then.
  Future<AccountCommandOutcome> _answer(
    Duration latency,
    void Function() apply,
  ) async {
    if (cut()) return const AccountCommandOutcome.unreachable();
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (cut()) return const AccountCommandOutcome.unreachable();
    apply();
    return const AccountCommandOutcome.done();
  }
}
