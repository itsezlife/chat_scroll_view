import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_rights_codec.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_facts.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:l/l.dart';
import 'package:listen/listen.dart' as listen;

/// What the user may do in each of the account's chats, as the server says it:
/// one value a chat, whichever way the server tells it.
///
/// The first of these that says anything:
///
/// | | The rights are |
/// | --- | --- |
/// | the chat was in the account's list and is gone from it | [ChatRights.removed], until it is back |
/// | its summary carries them | the summary's |
/// | its facts carry them ([AccountChatFacts]) | the facts' |
/// | none | [ChatRights.new]: nothing is denied beside what the chat's kind does |
///
/// A summary is pushed, so a change of the rights in it is here at once. A
/// group or channel gone from the list is kept as left, so the next launch,
/// whose list never had it, opens it so too, with or without the server; it is
/// the user's again once a list has it.
final class AccountChatRights {
  /// The rights the summaries of [chats] and the [facts] say. [chats] is null
  /// for an account nothing keeps current: its rights are the facts' alone.
  AccountChatRights({
    required AccountChatFacts facts,
    required listen.ValueListenable<List<ChatSummary>>? chats,
  }) : _facts = facts,
       _chats = chats {
    chats?.addListener(_onChats);
    _onChats();
  }

  final AccountChatFacts _facts;
  final listen.ValueListenable<List<ChatSummary>>? _chats;
  final foundation.ValueNotifier<int> _$changes = foundation.ValueNotifier(0);

  // The listed chats, whose summaries may carry the rights in them.
  Map<ChatId, ChatSummary> _$listed = const {};

  // The chats that left the list in this run.
  final Set<ChatId> _$removed = {};

  // The rights read last from each chat's summary, with their text: the same
  // text is the same value. Null for a text that did not decode.
  final Map<ChatId, (EncodedChatRights, ChatRights?)> _$read = {};
  bool _$disposed = false;

  /// The rights in [chat] now, as far as they are known: nothing is asked for
  /// them.
  ChatRights now(ChatId chat) {
    if (_$removed.contains(chat)) return const ChatRights.removed();
    return switch (_$listed[chat]?.rights) {
          final text? => _readOf(chat, text),
          null => null,
        } ??
        _facts.known(chat)?.rights ??
        const ChatRights();
  }

  /// The rights in [chat] as they are and as they change, for a chat on the
  /// screen: heard for as long as someone listens.
  foundation.ValueListenable<ChatRights> of(ChatId chat) =>
      _$RightsIn(this, chat);

  ChatRights? _readOf(ChatId chat, EncodedChatRights text) {
    if (_$read[chat] case (final read, final rights) when read == text) {
      return rights;
    }
    ChatRights? rights;
    try {
      rights = ChatRightsCodec.ofText(text);
    } on FormatException catch (error, stackTrace) {
      l.w('The rights in a chat were not read: $error', stackTrace);
    }
    _$read[chat] = (text, rights);
    return rights;
  }

  void _onChats() {
    final chats = _chats;
    if (chats == null) return;
    final listed = {
      for (final summary in chats.value)
        ChatId.ofAccount(summary.chat): summary,
    };
    for (final MapEntry(key: chat, value: summary) in _$listed.entries) {
      if (listed.containsKey(chat)) continue;
      _$removed.add(chat);
      // A conversation of two is deleted, never left: the other still has it.
      if (summary.kind != ChatKind.direct) _facts.leave(chat);
    }
    for (final chat in _$removed.where(listed.containsKey).toList()) {
      _$removed.remove(chat);
      if (listed[chat]?.kind != ChatKind.direct) _facts.rejoin(chat);
    }
    _facts.listed([
      for (final MapEntry(key: chat, value: summary) in listed.entries)
        if (summary.kind != ChatKind.direct) chat,
    ]);
    _$listed = listed;
    _$changes.value++;
  }

  /// Stops following the list. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _chats?.removeListener(_onChats);
    _$changes.dispose();
  }
}

/// [AccountChatRights.of]: over its sources only while it is listened to, so
/// there is nothing of it to free.
final class _$RightsIn extends foundation.ChangeNotifier
    implements foundation.ValueListenable<ChatRights> {
  _$RightsIn(this._rights, this._chat);

  final AccountChatRights _rights;
  final ChatId _chat;

  // Both null while nobody listens.
  foundation.ValueListenable<ChatFactsState>? _$facts;
  ChatRights? _$told;

  @override
  ChatRights get value => _rights.now(_chat);

  @override
  void addListener(void Function() listener) {
    if (!hasListeners) {
      _$told = value;
      _rights._$changes.addListener(_onSource);
      _$facts = _rights._facts.of(_chat)..addListener(_onSource);
    }
    super.addListener(listener);
  }

  @override
  void removeListener(void Function() listener) {
    super.removeListener(listener);
    if (hasListeners) return;
    _rights._$changes.removeListener(_onSource);
    _$facts?.removeListener(_onSource);
    _$facts = null;
    _$told = null;
  }

  void _onSource() {
    final next = value;
    if (next == _$told) return;
    _$told = next;
    notifyListeners();
  }
}
