import 'dart:math' as math;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/command_answer.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_reactions_adapter.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:content_model/content_model.dart' show MediaItemKind;

/// The user's messages, edits, deletes and read marks on the backend, each
/// attempt one call as the signed-in user ([AccountSession.signIn] when they
/// are not yet).
///
/// | | Call | Asked again |
/// | --- | --- | --- |
/// | a message | `send_message` | the message stored the first time, by its client message id |
/// | an edit | `edit_message` | applied once, by the edit's id |
/// | a delete | `delete_message` | a message gone, or never stored, is deleted |
/// | a read mark | `read_history`, tagged with this client's write tag | the mark never moves back |
/// | the user's reactions on a message | `set_message_reactions`, the whole set | the same set changes nothing |
/// | reactions read | `read_reactions`, or `read_all_reactions` | read once |
/// | a chat list command | the account's ([AccountCommands.chatState]) | |
///
/// Every sender reads a failure the same way:
///
/// | The backend | Answer |
/// | --- | --- |
/// | a timeout, no connection, an HTTP 5xx / 408 / 429, a transient slug, an answer that is not the function's | unreachable, with the wait the backend asked for |
/// | any other slug | refused with the slug |
///
/// The backend takes text alone: a message with media is denied, and an edit
/// that brings media refused.
final class AccountMessages$Supabase implements AccountMessages {
  /// The senders over [client], as [session]'s user. [writeTag] marks this
  /// client's read marks; a random one unless given.
  factory AccountMessages$Supabase(
    BackendClient client, {
    required AccountSession session,
    required AccountCommands commands,
    String? writeTag,
  }) => AccountMessages$Supabase._(
    sender: OutgoingMessageSender$Supabase._(client, session),
    edits: OutgoingEditSender$Supabase._(client, session),
    actions: ChatActionSender$Supabase._(
      client,
      session,
      commands,
      writeTag ?? _newWriteTag(),
    ),
  );

  const AccountMessages$Supabase._({
    required this.sender,
    required this.actions,
    required this.edits,
  });

  @override
  final OutgoingMessageSender<OutgoingPayload> sender;

  @override
  final ChatActionSender actions;

  @override
  final OutgoingEditSender<MessageEdit> edits;

  @override
  OutboxNumbering get numbering => const OutboxNumbering.server();

  @override
  bool get takesMedia => false;

  @override
  Future<List<OutgoingMediaItem>> mediaOnDevice() async => const [];

  /// Null: the chat's source and account sync hear the server themselves.
  @override
  OpenChatFeed? openChat(ChatId chatId, ChatDataSource source) => null;

  static String _newWriteTag() {
    final random = math.Random.secure();
    return [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  // [call]'s answer, never a throw for what the backend said. A chat of
  // another server is refused without a call.
  static Future<A> _asked<A>(
    ChatId chatId,
    Future<A> Function(int chat) call, {
    required A Function(Duration? retryAfter) unreachable,
    required A Function(String slug) refused,
  }) async {
    final chat = chatId.backendId;
    if (chat == null) return refused(AccountCommandOutcome.unknownChat);
    try {
      return await call(chat);
    } on BackendFailure catch (failure) {
      return switch (failure) {
        BackendFailure$Unreachable(:final retryAfter) => unreachable(
          retryAfter,
        ),
        BackendFailure$Refused(:final slug) => refused(slug),
        // Something else answered. Asked again it changes nothing, by the
        // ids the calls carry.
        BackendFailure$Malformed() => unreachable(null),
      };
    }
  }
}

/// Sends a message; see [AccountMessages$Supabase].
///
/// The body goes as the composer encoded it. The message sent is the one the
/// backend answers, not the one given: it trims the body, and may rewrite it
/// further, so every client shows the same text.
final class OutgoingMessageSender$Supabase
    implements OutgoingMessageSender<OutgoingPayload> {
  const OutgoingMessageSender$Supabase._(this._client, this._session);

  final BackendClient _client;
  final AccountSession _session;

  @override
  Future<OutgoingSendAnswer<OutgoingPayload>> send(
    OutgoingSendRequest<OutgoingPayload> request,
  ) async {
    final payload = request.payload;
    if (request.items.isNotEmpty) {
      return OutgoingSendAnswer.denied(
        _actionOf(payload.items.firstOrNull?.kind),
        const DenialReason.everyone(),
      );
    }
    return AccountMessages$Supabase._asked(
      ChatId.ofOutbox(request.chatId),
      (chat) async {
        final message = BackendAdapter.rowOf(
          (await _client.sendMessage(
            chat,
            senderId: (await _session.signIn()).id.value,
            content: payload.body,
            clientMessageId: request.clientMessageId,
          )).message,
        );
        return OutgoingSendAnswer.sent(
          serverMessageId: message.id,
          serverDate: message.createdAt,
          payloadAsStored: OutgoingPayload.fromWire(
            sender: payload.sender,
            body: message.content,
            extras: payload.extras,
          ),
        );
      },
      unreachable: (retryAfter) =>
          OutgoingSendAnswer.unreachable(retryAfter: retryAfter),
      refused: (slug) => OutgoingSendAnswer.rejected(slug, retryable: true),
    );
  }

  static CapabilityAction _actionOf(MediaItemKind? kind) => switch (kind) {
    MediaItemKind.video => CapabilityAction.sendVideo,
    MediaItemKind.animation => CapabilityAction.sendAnimation,
    MediaItemKind.file => CapabilityAction.sendFile,
    MediaItemKind.audio => CapabilityAction.sendAudio,
    MediaItemKind.voice => CapabilityAction.sendVoice,
    MediaItemKind.round => CapabilityAction.sendRoundVideo,
    _ => CapabilityAction.sendPhoto,
  };
}

/// Sends an edit; see [AccountMessages$Supabase].
final class OutgoingEditSender$Supabase
    implements OutgoingEditSender<MessageEdit> {
  const OutgoingEditSender$Supabase._(this._client, this._session);

  final BackendClient _client;
  final AccountSession _session;

  static const String _unsupportedCode = 'demo.media_unsupported';

  @override
  Future<OutgoingEditAnswer> send(
    OutgoingEditRequest<MessageEdit> request,
  ) async => request.items.isNotEmpty
      ? const OutgoingEditAnswer.rejected(_unsupportedCode)
      : AccountMessages$Supabase._asked(
          ChatId.ofOutbox(request.chatId),
          (chat) async {
            final target = request.target;
            await _client.editMessage(
              chat,
              senderId: (await _session.signIn()).id.value,
              content: request.edit.body,
              editId: request.id,
              messageId: target.sentId,
              clientMessageId: target.outgoingId,
            );
            return const OutgoingEditAnswer.applied();
          },
          unreachable: (retryAfter) =>
              OutgoingEditAnswer.unreachable(retryAfter: retryAfter),
          refused: OutgoingEditAnswer.rejected,
        );
}

/// Sends a delete, a read mark, reactions or a chat list command; see
/// [AccountMessages$Supabase].
final class ChatActionSender$Supabase implements ChatActionSender {
  const ChatActionSender$Supabase._(
    this._client,
    this._session,
    this._commands,
    this._writeTag,
  );

  final BackendClient _client;
  final AccountSession _session;
  final AccountCommands _commands;
  final String _writeTag;

  @override
  Future<ChatActionAnswer> send(ChatActionRequest request) async {
    final chatId = ChatId.ofOutbox(request.chatId);
    return switch (request.action) {
      ChatAction$Delete(:final message) => _applied(
        chatId,
        (chat) async => _client.deleteMessage(
          chat,
          senderId: (await _session.signIn()).id.value,
          messageId: message.sentId,
          clientMessageId: message.outgoingId,
        ),
      ),
      ChatAction$ReadMark(:final upTo) => _applied(
        chatId,
        (chat) => _client.readHistory(chat, maxId: upTo, writeTag: _writeTag),
      ),
      ChatAction$Reactions(:final message, :final reactions) => _applied(
        chatId,
        (chat) => _client.setMessageReactions(
          chat,
          reactions: [
            for (final reaction in reactions)
              BackendReactionsAdapter.textOf(reaction),
          ],
          messageId: message.sentId,
          clientMessageId: message.outgoingId,
        ),
      ),
      ChatAction$ReadReactions(:final messages) => _applied(
        chatId,
        (chat) => _client.readReactions(chat, messages.toList()..sort()),
      ),
      ChatAction$ReadAllReactions() => _applied(
        chatId,
        _client.readAllReactions,
      ),
      final action => CommandAnswer.of(_commands.chatState(chatId, action)),
    };
  }

  static Future<ChatActionAnswer> _applied(
    ChatId chatId,
    Future<void> Function(int chat) call,
  ) => AccountMessages$Supabase._asked(
    chatId,
    (chat) async {
      await call(chat);
      return const ChatActionAnswer.applied();
    },
    unreachable: (retryAfter) =>
        ChatActionAnswer.unreachable(retryAfter: retryAfter),
    refused: ChatActionAnswer.rejected,
  );
}

extension on EditTarget {
  int? get sentId => switch (this) {
    EditTarget$Sent(:final serverMessageId) => serverMessageId,
    EditTarget$Outgoing() => null,
  };

  String? get outgoingId => switch (this) {
    EditTarget$Sent() => null,
    EditTarget$Outgoing(:final clientMessageId) => clientMessageId,
  };
}
