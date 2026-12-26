import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDataSource, IChatMessage;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/command_answer.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:content_model/content_model.dart'
    show MediaItemId, MessageReactions;
import 'package:flutter/foundation.dart' show ValueListenable;

/// The user's messages, edits, deletes and read marks on the in-process
/// server, each a request like any other ([ChatServerRequests]) but for
/// [openChat]: while the server is cut off, at the call or by its end, the
/// answer is unreachable.
///
/// The rows are numbered by the device ([OutboxNumbering.local]), and
/// [openChat] tells a chat what the server does in it.
final class AccountMessages$Fake implements AccountMessages {
  /// The senders to [server], its messages read as [rows].
  ///
  /// [commands] takes the chat list's commands; without them such an action is
  /// refused. [ids] keeps the device's row ids across a restart.
  factory AccountMessages$Fake(
    ChatServer$Fake server, {
    required ChatServerRows rows,
    AccountCommands? commands,
    OutboxIdStore? ids,
  }) => AccountMessages$Fake._(
    server,
    rows,
    sender: OutgoingMessageSender$Fake._(server, rows),
    edits: OutgoingEditSender$Fake._(server),
    actions: ChatActionSender$Fake._(server, commands),
    numbering: OutboxNumbering.local(
      history: OutboxHistory$Fake(server, rows),
      ids: ids,
    ),
  );

  const AccountMessages$Fake._(
    this._server,
    this._rows, {
    required this.sender,
    required this.actions,
    required this.edits,
    required this.numbering,
  });

  final ChatServer$Fake _server;
  final ChatServerRows _rows;

  @override
  final OutgoingMessageSender<OutgoingPayload> sender;

  @override
  final ChatActionSender actions;

  @override
  final OutgoingEditSender<MessageEdit> edits;

  @override
  final OutboxNumbering numbering;

  @override
  bool get takesMedia => true;

  @override
  Future<List<OutgoingMediaItem>> mediaOnDevice() => _server.requests.answer(
    ChatServerRequest.mediaOnDevice,
    () => [
      for (final chatId in _server.chatIds) ...[
        for (final message in _server.history(chatId))
          for (final item in message.media.values)
            const OutgoingMediaItemCodec().decode(item),
        for (final change in _server.historyChanges(chatId).all.values)
          if (change case HistoryChange$Revised(:final media))
            for (final item in media.values)
              const OutgoingMediaItemCodec().decode(item),
      ],
    ],
  );

  /// No request ([ChatServerRequests] says why): the server's counter starts
  /// after the history [source] holds, and that history counts as read by the
  /// chat's peers.
  @override
  OpenChatFeed openChat(ChatId chatId, ChatDataSource source) {
    _server.open(chatId, nextId: source.nextInsertId);
    if (source.nextInsertId > 0) {
      _server.markRead(chatId, source.nextInsertId - 1);
    }
    // The deletes and edits of the source's own history an earlier run made:
    // kept by the server, applied to each row the source reads.
    if (source case final HistoryChangesSource shipped) {
      final changes = _server.historyChanges(chatId);
      for (final change in changes.all.values) {
        if (change case HistoryChange$Revised(:final media)) _rows.know(media);
      }
      shipped.followHistoryChanges(changes);
    }
    return OpenChatFeed$Fake._(_server, _rows, chatId);
  }
}

/// An open chat on the in-process server. The server is in the process, so its
/// own records are the copy a device would keep of what it was told.
final class OpenChatFeed$Fake implements OpenChatFeed {
  const OpenChatFeed$Fake._(this._server, this._rows, this._chatId);

  final ChatServer$Fake _server;
  final ChatServerRows _rows;
  final ChatId _chatId;

  @override
  Stream<OutboxStoredMessage> get deliveries => _server
      .deliveries(_chatId)
      .map(
        (message) => _rows.storedOf(
          message,
          reactions: _server.reactionsOf(_chatId, message.id),
        ),
      );

  @override
  ValueListenable<int?> get readPoint => _server.readUpTo(_chatId);

  @override
  Iterable<int> get reacted => _server.reactedIn(_chatId);

  @override
  MessageReactions? reactionsOf(int serverId) =>
      _server.reactionsOf(_chatId, serverId);

  @override
  bool isDeleted(int serverId) =>
      _server.historyChanges(_chatId).isDeleted(serverId);

  @override
  void sendStarted(ClientMessageId clientMessageId) => unawaited(
    _taken(
      ChatServerRequest.sendStarted,
      () => _server.sendStarted(_chatId, clientMessageId),
    ),
  );

  @override
  Map<MediaItemId, OutgoingMediaItem> mediaOf(int serverId) => {
    for (final MapEntry(:key, :value)
        in _server.storedMediaOf(_chatId, serverId).entries)
      if ((MediaItemId.tryParse(key), ChatServerRows.storedItem(value)) case (
        final id?,
        final item?,
      ))
        id: item,
  };

  @override
  Future<bool> removeItem(int serverId, MediaItemId item) => _taken(
    ChatServerRequest.removeItem,
    () => _server.editMessage(_chatId, serverId, removedItems: {'$item'}),
  );

  Future<bool> _taken(ChatServerRequest request, void Function() apply) async {
    try {
      await _server.requests.answer(request, apply);
      return true;
    } on ChatServerUnreachable {
      return false;
    } on ChatServerRefused {
      return false;
    }
  }
}

/// Sends a message; see [AccountMessages$Fake].
///
/// | The server | Answer |
/// | --- | --- |
/// | stores it, or has it already under its client message id | sent |
/// | has another next id than the one proposed | conflict |
/// | rejects it | rejected, retryable |
/// | refuses it as not allowed | denied |
/// | no longer has the user in the chat | denied, for the write access of a chat the user is not in |
/// | wants its items again | those items to upload again |
/// | is cut off while the call is out | unreachable; it may have stored the message, and the next attempt gets it back |
final class OutgoingMessageSender$Fake
    implements OutgoingMessageSender<OutgoingPayload> {
  const OutgoingMessageSender$Fake._(this._server, this._rows);

  final ChatServer$Fake _server;
  final ChatServerRows _rows;

  @override
  Future<OutgoingSendAnswer<OutgoingPayload>> send(
    OutgoingSendRequest<OutgoingPayload> request,
  ) async {
    final payload = request.payload;
    final chatId = ChatId.ofOutbox(request.chatId);
    final action = request.items.isEmpty
        ? CapabilityAction.sendText
        : CapabilityAction.sendPhoto;
    final ChatServerAnswer answer;
    try {
      answer = await _server.send(
        ChatServerSend(
          chatId: chatId,
          clientMessageId: request.clientMessageId,
          proposedId: request.proposedId,
          sender: payload.sender,
          body: payload.body,
          extras: payload.extras,
          itemIds: [for (final id in request.items.keys) '$id'],
          media: ChatServerRows.keptOf(payload, {
            for (final MapEntry(:key, :value) in request.items.entries)
              key: value.key,
          }),
        ),
      );
    } on ChatServerUnreachable {
      return const OutgoingSendAnswer.unreachable();
    } on ChatServerRefused catch (refused) {
      return switch (refused.code) {
        ChatServer$Fake.notAMember => OutgoingSendAnswer.denied(
          action,
          const DenialReason.noWriteAccess(
            WriteAccess.custom(ChatRights.removedAccess),
          ),
        ),
        final code => OutgoingSendAnswer.rejected(code, retryable: true),
      };
    }
    return switch (answer) {
      ChatServerAnswer$Accepted(:final message, :final missing) =>
        OutgoingSendAnswer.sent(
          serverMessageId: message.id,
          serverDate: message.sentAt,
          payloadAsStored: OutgoingPayload.fromWire(
            sender: message.sender,
            body: message.body,
            extras: message.extras,
          ),
          missing: _missing(chatId, missing),
        ),
      ChatServerAnswer$Conflict(:final nextId, :final missing) =>
        OutgoingSendAnswer.conflict(
          nextId: nextId,
          missing: _missing(chatId, missing),
        ),
      ChatServerAnswer$Rejected(:final code) => OutgoingSendAnswer.rejected(
        code,
        retryable: true,
      ),
      ChatServerAnswer$Denied() => OutgoingSendAnswer.denied(
        action,
        const DenialReason.everyone(),
      ),
      ChatServerAnswer$Reupload(:final itemIds) =>
        OutgoingSendAnswer.reuploadItems([
          for (final id in itemIds) MediaItemId.parse(id),
        ]),
    };
  }

  List<IChatMessage> _missing(
    ChatId chatId,
    List<ChatServerMessage> messages,
  ) => [
    for (final message in messages)
      _rows.rowOf(message, reactions: _server.reactionsOf(chatId, message.id)),
  ];
}

/// Sends an edit; see [AccountMessages$Fake].
///
/// | The server | Answer |
/// | --- | --- |
/// | applies it, its text and the media it brings together | applied |
/// | refuses it, or no longer stores the message | rejected |
final class OutgoingEditSender$Fake implements OutgoingEditSender<MessageEdit> {
  const OutgoingEditSender$Fake._(this._server);

  final ChatServer$Fake _server;

  static const String _refusedCode = 'demo.edit_refused';
  static const String _notFoundCode = 'demo.message_not_found';

  @override
  Future<OutgoingEditAnswer> send(
    OutgoingEditRequest<MessageEdit> request,
  ) async {
    try {
      return await _server.requests.answer(
        ChatServerRequest.edit,
        () => _apply(request),
      );
    } on ChatServerUnreachable {
      return const OutgoingEditAnswer.unreachable();
    } on ChatServerRefused catch (refused) {
      return OutgoingEditAnswer.rejected(refused.code);
    }
  }

  OutgoingEditAnswer _apply(OutgoingEditRequest<MessageEdit> request) {
    final chatId = ChatId.ofOutbox(request.chatId);
    final id = request.target.idOn(_server, chatId);
    if (id == null) return const OutgoingEditAnswer.rejected(_notFoundCode);
    final stored = _server.storedMediaOf(chatId, id);
    final media = {
      for (final item in request.edit.media ?? const <MessageEditItem>[])
        if (item.outgoing case final outgoing?)
          if (request.items.containsKey(item.shown.id) ||
              _hidesOtherwise(item, stored['${item.shown.id}']))
            '${item.shown.id}': const OutgoingMediaItemCodec().encode(outgoing),
    };
    return _server.applyEdit(chatId, id, body: request.edit.body, media: media)
        ? const OutgoingEditAnswer.applied()
        : const OutgoingEditAnswer.rejected(_refusedCode);
  }

  // Whether the edit changes the spoiler alone of an item the server keeps.
  static bool _hidesOtherwise(
    MessageEditItem item,
    Map<String, Object?>? stored,
  ) =>
      item.upload == null &&
      switch (stored == null ? null : ChatServerRows.storedItem(stored)) {
        final stored? => stored.spoiler != item.shown.spoiler,
        null => false,
      };
}

/// Sends a delete, a read mark, reactions or a chat list command; see
/// [AccountMessages$Fake].
///
/// | The server | Answer |
/// | --- | --- |
/// | deletes the message, or no longer stores it | applied |
/// | refuses the delete | rejected: dropped silently |
/// | a read mark | applied |
/// | takes the user's reactions, or no longer stores the message | applied |
/// | refuses the user's reactions | rejected with its code (`ReactionRefusal`) |
/// | reactions read, some or all | applied |
/// | a chat list command | the account's ([AccountCommands.chatState]) |
/// | any other kind | rejected: the account has no such action |
final class ChatActionSender$Fake implements ChatActionSender {
  const ChatActionSender$Fake._(this._server, this._commands);

  final ChatServer$Fake _server;
  final AccountCommands? _commands;

  static const String _refusedCode = 'demo.delete_refused';

  @override
  Future<ChatActionAnswer> send(ChatActionRequest request) async {
    final chatId = ChatId.ofOutbox(request.chatId);
    return switch (request.action) {
      ChatAction$Delete(:final message) => _reached(
        ChatServerRequest.deleteMessage,
        () {
          final id = message.idOn(_server, chatId);
          // Gone already: a resend of a delete applied before.
          if (id == null || _server.applyDelete(chatId, id)) {
            return const ChatActionAnswer.applied();
          }
          return const ChatActionAnswer.rejected(_refusedCode);
        },
      ),
      ChatAction$ReadMark(:final upTo) => _reached(
        ChatServerRequest.readMark,
        () {
          _server.markReadByUser(chatId, upTo);
          return const ChatActionAnswer.applied();
        },
      ),
      ChatAction$Reactions(:final message, :final reactions) => _reached(
        ChatServerRequest.react,
        () {
          final id = message.idOn(_server, chatId);
          // Gone: nothing is left to react to.
          if (id == null) return const ChatActionAnswer.applied();
          return switch (_server.applyReactions(chatId, id, reactions)) {
            null => const ChatActionAnswer.applied(),
            final code => ChatActionAnswer.rejected(code),
          };
        },
      ),
      ChatAction$ReadReactions(:final messages) => _reached(
        ChatServerRequest.readReactions,
        () {
          _server.seeReactions(chatId, messages);
          return const ChatActionAnswer.applied();
        },
      ),
      ChatAction$ReadAllReactions() => _reached(
        ChatServerRequest.readReactions,
        () {
          _server.seeReactions(chatId);
          return const ChatActionAnswer.applied();
        },
      ),
      final action => CommandAnswer.of(_commands?.chatState(chatId, action)),
    };
  }

  Future<ChatActionAnswer> _reached(
    ChatServerRequest request,
    ChatActionAnswer Function() apply,
  ) async {
    try {
      return await _server.requests.answer(request, apply);
    } on ChatServerUnreachable {
      return const ChatActionAnswer.unreachable();
    } on ChatServerRefused catch (refused) {
      return ChatActionAnswer.rejected(refused.code);
    }
  }
}

extension on EditTarget {
  // The id the message is stored at; null for one sent that never was, or is
  // gone.
  int? idOn(ChatServer$Fake server, ChatId chatId) => switch (this) {
    EditTarget$Sent(:final serverMessageId) => serverMessageId,
    EditTarget$Outgoing(:final clientMessageId) => server.idOfClientMessage(
      chatId,
      clientMessageId,
    ),
  };
}
