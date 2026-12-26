import 'dart:async';
import 'dart:developer' as dev;
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_facts.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_open_position_resolver.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:flutter/foundation.dart';

/// The steps of opening a chat, whichever source its messages come from: what
/// every [ChatRepository] shares.
///
/// | Step | |
/// | --- | --- |
/// | the source | the one the outbox kept from an earlier open, else a new one |
/// | the outbox | bound to the source and restored: the messages an earlier run left sending are in |
/// | the facts | what the device kept of them, the server asked beside |
/// | the read mark | the latest of what the server, the account's list and the device's own unsent mark say |
/// | the position | from the read mark and the reading position kept on the device |
final class ChatOpening {
  /// Opens chats sending through [outbox] as [session]'s user, their places
  /// and unsent texts kept in [centerBands] and [drafts].
  ///
  /// [facts] is what the app knows of each chat, [rights] what the user may do
  /// in it. [accountReadMark] is the read mark the account's chat list has of
  /// a chat; null where account sync does not run.
  const ChatOpening({
    required AppOutbox outbox,
    required AccountSession session,
    required ChatCenterBandStore centerBands,
    required DraftStore drafts,
    required AccountChatFacts facts,
    required AccountChatRights rights,
    required int? Function(ChatId chatId)? accountReadMark,
  }) : _outbox = outbox,
       _session = session,
       _centerBands = centerBands,
       _drafts = drafts,
       _facts = facts,
       _rights = rights,
       _accountReadMark = accountReadMark;

  final AppOutbox _outbox;
  final AccountSession _session;
  final ChatCenterBandStore _centerBands;
  final DraftStore _drafts;
  final AccountChatFacts _facts;
  final AccountChatRights _rights;
  final int? Function(ChatId chatId)? _accountReadMark;

  /// Opens [chatId], its source made by [load] where the outbox holds none.
  Future<OpenedChat> open(
    ChatId chatId, {
    required ChatDeliveryKind kind,
    required Future<ChatDataSource> Function() load,
    required bool outlivesLaunch,
  }) async {
    // Beside the messages: the device's copy, never the server's answer.
    final facts = _facts.open(chatId);
    final chat = _outbox.chat(chatId);
    final source = chat.source ?? await _load(chat, load);
    final OutboxBinding binding;
    try {
      binding = chat.bind(source, delivery: kind.delivery);
    } on Object {
      if (!chat.holds(source)) source.dispose();
      rethrow;
    }
    // Messages an earlier run left sending come back first.
    await chat.restore();

    // What a source can do beside its messages is a contract it declares.
    final marks = switch (source) {
      final ChatReadMarkSource marks => marks,
      _ => null,
    };
    final followsAccount = _accountReadMark != null;
    final sendsReadMarks = followsAccount || (marks?.keepsReadMark ?? false);
    final readMark = await _readMark(
      chatId,
      binding,
      marks,
      kept: sendsReadMarks,
    );

    // Beside the position, which may ask the server for rows.
    final draft = outlivesLaunch
        ? _draftOf(chatId)
        : Future<ComposerDraft?>.value();
    final centerBand = outlivesLaunch ? await _centerBands.read(chatId) : null;
    final position =
        await ChatOpenPositionResolver(
          source,
          isSelfMessage: (message) => message.isFrom(_session.user?.id),
        ).resolve(
          storedLastRead: readMark,
          // No row is loaded yet to walk back through: a saved message the
          // server keeps deleted lands on the nearest older one here.
          savedCenterBand: switch (centerBand) {
            final band? => ChatCenterBand(
              messageId: chat.keptAtOrBefore(band.messageId),
              offsetFromMessageTop: band.offsetFromMessageTop,
            ),
            null => null,
          },
        );
    return OpenedChat(
      chatId: chatId,
      source: source,
      outbox: chat,
      facts: await facts,
      rights: _rights.of(chatId),
      readMark: readMark,
      position: position,
      centerBand: centerBand,
      draft: await draft,
      window: switch (source) {
        final ChatOpenWindowSource window => window,
        _ => ChatOpenWindowSource.none,
      },
      outlivesLaunch: outlivesLaunch,
      followsAccount: followsAccount,
      sendsReadMarks: sendsReadMarks,
      readElsewhere: _$ReadElsewhere(binding),
      historyStale: _$HistoryStale(binding),
    );
  }

  // The chat may have been opened a second time while its source loaded (left
  // and opened again): the outbox keeps the first source, and one is enough.
  static Future<ChatDataSource> _load(
    OutboxChat chat,
    Future<ChatDataSource> Function() load,
  ) async {
    final loaded = await load();
    final held = chat.source;
    if (held == null || identical(held, loaded)) return loaded;
    loaded.dispose();
    return held;
  }

  // Three places know how far the chat was read: the server that keeps the
  // chat's mark itself, the account's chat list (with a read made in the list
  // that the server has not confirmed), and the outbox (a mark of this device
  // still to be sent). A read never goes back, so the latest of them wins,
  // whoever says it: each of the others is only behind.
  //
  // All three are the server's message ids; the answer is the chat's row. Null
  // where nobody knows (a thread the account's list does not have): the chat
  // opens without an unread boundary and reads nothing it has not shown.
  Future<int?> _readMark(
    ChatId chatId,
    OutboxBinding binding,
    ChatReadMarkSource? marks, {
    required bool kept,
  }) async {
    final account = _accountReadMark?.call(chatId);
    final server = await marks?.openingReadMark();
    if (!kept) return null;
    return switch (_later(_later(server, account), binding.pendingReadMark)) {
      final mark? => binding.rowOfReadMark(mark),
      null => null,
    };
  }

  static int? _later(int? a, int? b) => switch ((a, b)) {
    (final a?, final b?) => math.max(a, b),
    (final a, final b) => a ?? b,
  };

  // No draft is better than no chat: one that cannot be read is none.
  Future<ComposerDraft?> _draftOf(ChatId chatId) async {
    try {
      return await _drafts.read(chatId);
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading the draft failed',
        name: 'chat_draft',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }
}

/// The binding's reads on another device, without how far they went.
final class _$ReadElsewhere implements Listenable {
  _$ReadElsewhere(this._binding);

  final OutboxBinding _binding;

  // The binding's listener of each callback, to take it away again.
  final Map<VoidCallback, void Function(int upTo)> _$heard = {};

  @override
  void addListener(VoidCallback listener) {
    if (_$heard.containsKey(listener)) return;
    void heard(int _) => listener();
    _$heard[listener] = heard;
    _binding.addReadElsewhereListener(heard);
  }

  @override
  void removeListener(VoidCallback listener) {
    if (_$heard.remove(listener) case final heard?) {
      _binding.removeReadElsewhereListener(heard);
    }
  }
}

/// The binding's changes too many to list.
final class _$HistoryStale implements Listenable {
  const _$HistoryStale(this._binding);

  final OutboxBinding _binding;

  @override
  void addListener(VoidCallback listener) =>
      _binding.addHistoryStaleListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _binding.removeHistoryStaleListener(listener);
}
