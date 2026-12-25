import 'dart:async';

import 'package:chat_outbox/chat_outbox.dart' show ChatOutbox, OutgoingReceipts;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatListLocalChange$Read,
        ChatListLocalChange$ReadUpTo,
        ChatListLocalChanges,
        ChatListLocalSlot;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:flutter/widgets.dart' show AppLifecycleListener;

/// The account kept current by account sync: the [engine] over the server's
/// update log ([SyncSource]) and the app database's account cache, the headless [chatList], the user's
/// changes to it the server has not confirmed ([localChanges]: the chat
/// list's and an open chat's reads), and the outbox's [receipts] (echoes,
/// the second check).
///
/// The host's inputs to the engine are fed here: the app's visibility
/// (`AppLifecycleListener`) is the engine's foreground; the live feed's
/// resubscribe, the source's own, is the engine's reconnect.
final class AccountSync {
  /// Keeps [store] equal to [source] under [policy], showing Updating on
  /// [connection]; [outbox]'s messages get their receipts. [chatBoxes]
  /// catches each cached chat up on its own when the log answers too long
  /// (the engine's chat-box tier).
  AccountSync({
    required SyncSource source,
    required SyncStore store,
    required ChatOutbox<Object?> outbox,
    this.chatBoxes,
    ConnectionMonitor? connection,
    SyncPolicy policy = SyncPolicy.mobile,
  }) {
    engine = SyncEngine(
      source: source,
      store: store,
      policy: policy,
      connection: connection,
      chatBoxes: chatBoxes,
    );
    chatList = ChatList(engine: engine, store: store, source: source);
    receipts = OutgoingReceipts(outbox);
    _$stopReceipts = receipts.follow(engine);
  }

  /// The engine's chat-box tier, which an open chat follows too; null
  /// without one.
  final MessageCatchUp? chatBoxes;

  /// The engine.
  late final SyncEngine engine;

  /// The chat list, headless.
  late final ChatList chatList;

  /// The user's changes to the chat list the server has not confirmed,
  /// shown over [chatList] at once: the list's commands put theirs, and an
  /// open chat puts each read it makes, so the list's count drops as the
  /// chat reads, before the read mark reaches the server.
  final ChatListLocalChanges localChanges = ChatListLocalChanges();

  /// The server's receipts of the user's messages.
  late final OutgoingReceipts receipts;

  late final void Function() _$stopReceipts;
  AppLifecycleListener? _$lifecycle;
  bool _$disposed = false;

  /// The chat list as a foundation listenable, for a widget.
  late final foundation.ValueListenable<List<ChatSummary>> summaries =
      ValueListenableBridge(chatList);

  /// Starts: the cached chat list, the engine, and the app's visibility as
  /// its foreground. [onWifi] picks the launch's count cutoff.
  void start({bool onWifi = false}) {
    if (_$disposed || _$lifecycle != null) return;
    unawaited(chatList.load());
    engine.launched(onWifi: onWifi);
    _$lifecycle = AppLifecycleListener(
      onHide: () => engine.foregroundChanged(foreground: false),
      onShow: () => engine.foregroundChanged(foreground: true),
    );
  }

  /// The server's unread count of [chatId] (null while the list has no
  /// summary of it): the page-down counter's. The caller disposes it.
  MappedValueListenable<List<ChatSummary>, int?> unreadOf(ChatId chatId) =>
      _countOf(chatId, (summary) => summary.unreadCount);

  /// How many of the user's messages in [chatId] have a reaction the user
  /// has not seen, by the server (null while the list has no summary of it).
  /// The caller disposes it.
  MappedValueListenable<List<ChatSummary>, int?> unreadReactionsOf(
    ChatId chatId,
  ) => _countOf(chatId, (summary) => summary.unreadReactions);

  /// Calls [told] with each message of [chatId] whose reactions the server
  /// tells anew, in the commit that has them; null for none left. Answers
  /// what stops it.
  void Function() followReactionsOf(
    ChatId chatId,
    void Function(int message, MessageReactions? reactions) told,
  ) => engine.followCommits((commit) {
    for (final update in commit.updates) {
      if (update case SyncUpdate$MessageReactions(
        :final chat,
        :final message,
        :final reactions,
      ) when chat == chatId) {
        told(message, reactions);
      }
    }
  });

  MappedValueListenable<List<ChatSummary>, int?> _countOf(
    ChatId chatId,
    int Function(ChatSummary summary) count,
  ) => summaries.map(
    (chats) => switch ([
      for (final summary in chats)
        if (summary.chat == chatId) summary,
    ]) {
      [final summary, ...] => count(summary),
      _ => null,
    },
  );

  /// The read mark of [chatId] as far as this device knows (a server
  /// message id): the server's, or a read made here it has not confirmed
  /// yet ([localChanges]); null while the list has no summary of it.
  int? readMarkOf(ChatId chatId) {
    final summary = [
      for (final summary in summaries.value)
        if (summary.chat == chatId) summary,
    ].firstOrNull;
    if (summary == null) return null;
    return switch (localChanges.changeOf(
      summary.chat,
      ChatListLocalSlot.read,
    )) {
      ChatListLocalChange$ReadUpTo(:final upTo)
          when upTo > summary.readInboxMaxId =>
        upTo,
      // Read from the list: up to its top message.
      ChatListLocalChange$Read() => switch (summary.topMessage?.id) {
        final top? when top > summary.readInboxMaxId => top,
        _ => summary.readInboxMaxId,
      },
      _ => summary.readInboxMaxId,
    };
  }

  /// Stops the engine, the list and the receipts. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$lifecycle?.dispose();
    _$stopReceipts();
    receipts.dispose();
    chatList.dispose();
    localChanges.dispose();
    engine.dispose();
  }
}
