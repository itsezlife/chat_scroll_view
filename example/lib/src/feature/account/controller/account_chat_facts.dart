import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_facts_codec.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_records.dart';
import 'package:chat_scroll_view_example/src/common/util/server_return_watch.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:content_model/content_model.dart'
    show KeyValueStore, StoredValue, SyncEngine, SyncUpdate$ChatSummary;
import 'package:flutter/foundation.dart';
import 'package:l/l.dart';

/// The facts of the account's chats ([AccountChats.facts]), as far as the app
/// knows them: the device's copy first, then the server's answer in its place.
///
/// | The server is asked | |
/// | --- | --- |
/// | the first time a chat's facts are wanted | [of] |
/// | as a chat opens, unless its answer is [freshness] young | [open] |
/// | when account sync told the chat again and someone listens to its facts: at once, or as the answer held turns [freshness] old | [follow], [refresh] |
/// | when the account's list lost the chat, or has it again, and someone listens | [leave], [rejoin] |
/// | after it was not reached, once it is again or the chat opens | by itself, [open] |
/// | after it refused, as the chat opens | [open] |
///
/// The log tells a chat again for much that is none of its facts (a mute, a
/// reaction read), so what it tells is a hint and not a reason to ask each
/// time. What must reach an open chat at once is told by the summary itself
/// (the user's rights).
///
/// That the user is no longer in a chat is the account's list's to tell
/// ([leave]) and to take back ([rejoin], [listed]): it is kept from one launch
/// to the next, and an answer that says nothing of it does not undo it.
///
/// One request at a time for each chat: one wanted meanwhile joins it, so an
/// answer never takes the place of a newer one. A failure leaves the facts as
/// they were.
final class AccountChatFacts {
  /// The facts [chats] answers, kept in [storage]; [reachable] says when a
  /// server that was not reached is worth asking again.
  AccountChatFacts({
    required AccountChats chats,
    required KeyValueStore storage,
    required ValueListenable<bool> reachable,
    this.freshness = defaultFreshness,
    DateTime Function() now = DateTime.now,
  }) : _chats = chats,
       _now = now,
       _records = ChatRecords(storage, namespace: namespace) {
    _returns = ServerReturnWatch(reachable, _askAgain);
  }

  /// The key-value namespace of the kept facts, a record a chat.
  static const String namespace = 'chat_facts';

  /// The [freshness] unless given.
  static const Duration defaultFreshness = Duration(minutes: 1);

  /// How long an answer is good enough not to ask again.
  final Duration freshness;

  final AccountChats _chats;
  final DateTime Function() _now;
  late final ServerReturnWatch _returns;
  final ChatRecords _records;
  final Map<ChatId, _$Held> _$held = {};

  // The chats the account's list has: a removal kept of one is over.
  final Set<ChatId> _$listed = {};
  final List<void Function()> _$unfollow = [];
  bool _$disposed = false;

  /// The facts of [chat] as they are and as they change. Wanted for the first
  /// time, the device's copy is read and the server asked.
  ValueListenable<ChatFactsState> of(ChatId chat) => _heldOf(chat).state;

  /// The facts of [chat] the app has now; null for a chat nobody wanted yet.
  /// Asks nothing.
  ChatFacts? known(ChatId chat) => _$held[chat]?.state.value.facts;

  /// The facts of [chat] for a screen that opens it: with the device's copy
  /// read, and the server asked unless it just answered. It never waits for
  /// the server.
  Future<ValueListenable<ChatFactsState>> open(ChatId chat) async {
    final known = _$held.containsKey(chat);
    final held = _heldOf(chat);
    if (known) _want(chat, held);
    await held.kept;
    return held.state;
  }

  /// The server told [chat] again, so its facts may have changed: they are
  /// asked for when someone listens to them, and no sooner than the answer
  /// held is [freshness] old. Of a chat nobody listens to they are left for
  /// when it opens.
  void refresh(ChatId chat) {
    final held = _$held[chat];
    if (held == null || _$disposed) return;
    held.changed = true;
    if (held.state.isWatched) _want(chat, held);
  }

  /// The user is no longer in [chat], as the account's list tells before the
  /// server is asked: kept, so the next launch opens the chat so too, and an
  /// answer to what was asked before is dropped.
  void leave(ChatId chat) {
    _$listed.remove(chat);
    _replace(
      chat,
      ChatFacts(
        rights: const ChatRights.removed(),
        documents: known(chat)?.documents ?? const {},
      ),
    );
  }

  /// The account's list has [chats]: one an earlier run kept as left is the
  /// user's again.
  void listed(Iterable<ChatId> chats) {
    for (final chat in chats) {
      if (_$listed.add(chat) && _isLeft(known(chat))) rejoin(chat);
    }
  }

  static bool _isLeft(ChatFacts? facts) => switch (facts?.rights) {
    ChatRights(:final member) => !member,
    null => false,
  };

  /// The user is in [chat] again: what was kept of it as [leave] left it goes.
  void rejoin(ChatId chat) => _replace(chat, null);

  void _replace(ChatId chat, ChatFacts? facts) {
    if (_$disposed) return;
    unawaited(_keep(chat, facts));
    final held = _$held[chat];
    if (held == null) return;
    held
      ..told += 1
      ..answeredAt = null
      ..state.value = ChatFactsState.loading(facts ?? const ChatFacts());
    if (held.state.isWatched) _want(chat, held);
  }

  // Asks where the answer held is old or none; a fresh one that may have
  // changed is asked for once it is old, if someone still listens then.
  void _want(ChatId chat, _$Held held) {
    if (held.asking || _$disposed) return;
    final left = _freshFor(held);
    if (left <= Duration.zero) {
      unawaited(_ask(chat, held));
    } else if (held.changed) {
      held.later ??= Timer(left, () {
        held.later = null;
        if (held.changed && held.state.isWatched) _want(chat, held);
      });
    }
  }

  // How long the answer held is still fresh. A device's clock may be set back
  // meanwhile: an answer of the future is old.
  Duration _freshFor(_$Held held) =>
      switch ((held.state.value, held.answeredAt)) {
        (ChatFactsState$Failed(), _) || (_, null) => Duration.zero,
        (_, final answeredAt?) => switch (_now().difference(answeredAt)) {
          final age when age.isNegative => Duration.zero,
          final age => freshness - age,
        },
      };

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
    if (_$disposed || held.answeredAt != null || held.told > 0) return;
    if (_isLeft(facts) && _$listed.contains(chat)) {
      unawaited(_keep(chat, null));
      return;
    }
    held.state.value = switch (held.state.value) {
      ChatFactsState$Failed() => ChatFactsState.failed(facts),
      _ => ChatFactsState.loading(facts),
    };
  }

  Future<void> _ask(ChatId chat, _$Held held) async {
    held.later?.cancel();
    held
      ..later = null
      ..asking = true
      ..changed = false
      ..unreached = false
      ..state.value = ChatFactsState.loading(held.state.value.facts);
    final told = held.told;
    ChatFacts? answer;
    try {
      answer = await _chats.facts(chat);
    } on ChatsUnreachable catch (error) {
      l.i('The facts of a chat wait for the server: $error');
      held.unreached = true;
    } on Object catch (error, stackTrace) {
      l.w('The facts of a chat were refused: $error', stackTrace);
    }
    // What the device kept says whether the user left the chat.
    await held.kept;
    if (_$disposed) return;
    held.asking = false;
    if (told != held.told) {
      // Asked before the user left the chat, or was let back in.
      if (held.state.isWatched) _want(chat, held);
      return;
    }
    final had = held.state.value.facts;
    if (answer != null) {
      final said = _isLeft(had)
          ? answer.withRights(const ChatRights.removed())
          : answer;
      held.answeredAt = _now();
      if (said != had) unawaited(_keep(chat, said));
      // The same facts stay the same value: nothing over them is redone.
      held.state.value = ChatFactsState.loaded(said == had ? had : said);
    } else {
      held.state.value = ChatFactsState.failed(had);
    }
    // One that failed waits for the server, or the next open.
    if (answer != null && held.changed && held.state.isWatched) {
      _want(chat, held);
    }
  }

  // Null keeps nothing of the chat.
  Future<void> _keep(ChatId chat, ChatFacts? facts) async {
    try {
      await _records.write(chat, switch (facts) {
        final facts? => StoredValue(
          const ChatFactsCodec().encode(facts),
          version: ChatFactsCodec.version,
        ),
        null => null,
      });
    } on Object catch (error, stackTrace) {
      l.w('The facts of a chat were not kept: $error', stackTrace);
    }
  }

  void _askAgain() {
    for (final MapEntry(key: chat, value: held) in _$held.entries.toList()) {
      if (held.unreached && !held.asking) {
        unawaited(_ask(chat, held));
      }
    }
  }

  /// Stops following and frees the facts; an answer still on its way is
  /// dropped. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _returns.dispose();
    for (final stop in _$unfollow) {
      stop();
    }
    for (final held in _$held.values) {
      held.later?.cancel();
      held.state.dispose();
    }
  }
}

/// One chat's facts, and where their request is.
final class _$Held {
  final _$State state = _$State(const ChatFactsState.loading(ChatFacts()));

  /// The read of the device's copy.
  Future<void> kept = Future.value();

  /// Whether the server is asked now.
  bool asking = false;

  /// Whether the server was not reached when it was asked last.
  bool unreached = false;

  /// Whether the server told the chat again after it was asked.
  bool changed = false;

  /// How many times the account's list told whether the user is in the chat.
  int told = 0;

  /// When the server answered last in this run; null before it did.
  DateTime? answeredAt;

  /// Asks again when the answer held is old.
  Timer? later;
}

/// The state of one chat's facts, which knows whether anyone looks at it.
final class _$State extends ValueNotifier<ChatFactsState> {
  _$State(super._value);

  bool get isWatched => hasListeners;
}
