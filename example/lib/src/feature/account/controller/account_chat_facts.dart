import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_facts_codec.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_records.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:l/l.dart';
import 'package:listen/listen.dart' as listen;

/// The facts of the account's chats ([AccountChats.facts]), as far as the app
/// knows them: the device's copy first, then the server's answer in its place.
///
/// | The server is asked | |
/// | --- | --- |
/// | as a chat opens | [open] |
/// | the first time a chat's facts are wanted | [of] |
/// | when account sync tells the chat again | [follow], [refresh] |
/// | after a failure, once the connection is back | by itself |
///
/// One request at a time for each chat: one wanted meanwhile joins it, and a
/// change told meanwhile asks once more after it, so an answer never takes the
/// place of a newer one. A failure leaves the facts as they were.
final class AccountChatFacts {
  /// The facts [chats] answers, kept in [storage]; [connection] says when a
  /// request that failed is worth trying again.
  AccountChatFacts({
    required AccountChats chats,
    required KeyValueStore storage,
    required listen.ValueListenable<ConnectionStatus> connection,
  }) : _chats = chats,
       _connection = connection,
       _records = ChatRecords(storage, namespace: namespace) {
    connection.addListener(_onConnection);
  }

  /// The key-value namespace of the kept facts, a record a chat.
  static const String namespace = 'chat_facts';

  final AccountChats _chats;
  final listen.ValueListenable<ConnectionStatus> _connection;
  final ChatRecords _records;
  final Map<ChatId, _$Held> _$held = {};
  final List<void Function()> _$unfollow = [];
  bool _$disposed = false;

  /// The facts of [chat] as they are and as they change. Wanted for the first
  /// time, the device's copy is read and the server asked.
  foundation.ValueListenable<ChatFactsState> of(ChatId chat) =>
      _heldOf(chat).state;

  /// The facts of [chat] for a screen that opens it: with the device's copy
  /// read, and the server asked anew. It never waits for the server.
  Future<foundation.ValueListenable<ChatFactsState>> open(ChatId chat) async {
    final known = _$held.containsKey(chat);
    final held = _heldOf(chat);
    if (known && !held.asking) unawaited(_ask(chat, held));
    await held.kept;
    return held.state;
  }

  /// Asks for the facts of [chat] again, which the server says changed; a chat
  /// nobody wanted yet is left for when it is.
  void refresh(ChatId chat) {
    final held = _$held[chat];
    if (held == null || _$disposed) return;
    if (held.asking) {
      held.changed = true;
    } else {
      unawaited(_ask(chat, held));
    }
  }

  /// Follows [engine] until [dispose]: a chat whose summary the server tells
  /// again, or lists again after a gap, may have other facts.
  void follow(SyncEngine engine) => _$unfollow.add(
    engine.followCommits((commit) {
      final told = commit.updates.isEmpty
          ? commit.chats
          : [
              for (final update in commit.updates)
                if (update case SyncUpdate$ChatSummary(:final summary)) summary,
            ];
      for (final summary in told) {
        refresh(ChatId.ofAccount(summary.chat));
      }
    }),
  );

  _$Held _heldOf(ChatId chat) {
    if (_$held[chat] case final held?) return held;
    final held = _$held[chat] = _$Held();
    held.kept = _readKept(chat, held);
    if (!_$disposed) unawaited(_ask(chat, held));
    return held;
  }

  // The device's copy shows until the server answers; one read after the
  // answer is older.
  Future<void> _readKept(ChatId chat, _$Held held) async {
    final ChatFacts facts;
    try {
      final record = await _records.read(chat);
      if (record == null || record.version != ChatFactsCodec.version) return;
      facts = const ChatFactsCodec().decode(record.value);
    } on Object catch (error, stackTrace) {
      l.w('The kept facts of a chat were not read: $error', stackTrace);
      return;
    }
    if (_$disposed || held.answered) return;
    held.state.value = switch (held.state.value) {
      ChatFactsState$Failed() => ChatFactsState.failed(facts),
      _ => ChatFactsState.loading(facts),
    };
  }

  Future<void> _ask(ChatId chat, _$Held held) async {
    held
      ..asking = true
      ..changed = false
      ..state.value = ChatFactsState.loading(held.state.value.facts);
    ChatFacts? answer;
    try {
      answer = await _chats.facts(chat);
    } on ChatsUnreachable catch (error) {
      l.i('The facts of a chat wait for the server: $error');
    } on Object catch (error, stackTrace) {
      l.w('The facts of a chat were refused: $error', stackTrace);
    }
    if (_$disposed) return;
    held.asking = false;
    final had = held.state.value.facts;
    if (answer != null) {
      final said = answer;
      held.answered = true;
      if (said != had) unawaited(_keep(chat, said));
      // The same facts stay the same value: nothing over them is redone.
      held.state.value = ChatFactsState.loaded(said == had ? had : said);
    } else {
      held.state.value = ChatFactsState.failed(had);
    }
    if (held.changed) unawaited(_ask(chat, held));
  }

  Future<void> _keep(ChatId chat, ChatFacts facts) async {
    try {
      await _records.write(
        chat,
        StoredValue(
          const ChatFactsCodec().encode(facts),
          version: ChatFactsCodec.version,
        ),
      );
    } on Object catch (error, stackTrace) {
      l.w('The facts of a chat were not kept: $error', stackTrace);
    }
  }

  void _onConnection() {
    if (_connection.value != ConnectionStatus.online) return;
    for (final MapEntry(key: chat, value: held) in _$held.entries.toList()) {
      if (held.state.value is ChatFactsState$Failed && !held.asking) {
        unawaited(_ask(chat, held));
      }
    }
  }

  /// Stops following and frees the facts; an answer still on its way is
  /// dropped. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _connection.removeListener(_onConnection);
    for (final stop in _$unfollow) {
      stop();
    }
    for (final held in _$held.values) {
      held.state.dispose();
    }
  }
}

/// One chat's facts, and where their request is.
final class _$Held {
  final foundation.ValueNotifier<ChatFactsState> state =
      foundation.ValueNotifier(const ChatFactsState.loading(ChatFacts()));

  /// The read of the device's copy.
  Future<void> kept = Future.value();

  /// Whether the server is asked now.
  bool asking = false;

  /// Whether the server told of a change after it was asked.
  bool changed = false;

  /// Whether the server answered in this run.
  bool answered = false;
}
