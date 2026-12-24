import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_reactions_adapter.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_sync_dto.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_message_preview.dart';
import 'package:chat_scroll_view_example/src/features/notifications/notify_settings_codec.dart';
import 'package:content_model/content_model.dart';

/// The demo backend's account sync DTOs as the sync domain, for the user
/// [userId]: fields to fields, nothing decoded here.
///
/// What the wire does not carry is derived, never computed from counters:
///
/// | Domain | From |
/// | --- | --- |
/// | a chat's id | `backend.<chat_id>`, the message cache's key of the backend chat |
/// | a message's row | the message the chat would show, in the cache's body form ([codec]) |
/// | a preview | the message's body through `ChatMessagePreview` (one line, inline styles kept, a lone sticker named by its emoji); the chat list's top: the server's `content_preview` as words |
/// | outgoing | the sender is [userId] (a new message: the server's `outgoing`) |
/// | muted | `muted_until` after [now] |
/// | avatar version | a hash of the picture's address: a new picture is a new address |
/// | a message's reactions | the update's picture ([BackendReactionsAdapter]); a new message has none |
/// | the counters of an update | its `counters`, as the server counted them |
/// | a chat filter's kinds | `include_kinds`, a kind this build does not know passed over |
final class BackendSyncAdapter {
  /// The adapter of [userId]'s updates.
  const BackendSyncAdapter({
    required this.userId,
    this.codec = const ChatMessageCacheCodec(),
    this.now = _utcNow,
  });

  /// The device's demo user.
  final int userId;

  /// The message cache's row form of a message.
  final Codec<IChatMessage, CachedMessage> codec;

  /// The present, for whether a chat is muted.
  final DateTime Function() now;

  static DateTime _utcNow() => DateTime.now().toUtc();

  /// A state.
  SyncState stateOf(BackendStateDto dto) =>
      SyncState(pts: dto.pts, date: _seconds(dto.date));

  /// A log row as the batch it is.
  UpdateBatch batchOf(BackendUpdateDto dto) => UpdateBatch(
    [updateOf(dto)],
    pts: dto.pts,
    ptsCount: dto.ptsCount,
    date: dto.at.toUtc(),
  );

  /// A difference.
  Difference differenceOf(BackendDifferenceDto dto) {
    final state = stateOf(dto.state);
    if (dto.tooLong) return Difference.tooLong(state);
    final updates = [for (final row in dto.updates) updateOf(row)];
    if (dto.slice) return Difference.slice(updates, state);
    if (updates.isEmpty) return Difference.empty(state);
    return Difference.complete(updates, state);
  }

  /// A log row's change.
  SyncUpdate updateOf(BackendUpdateDto dto) {
    CachedChatId chat() => switch (dto.chatId) {
      final id? => BackendChatDataSource.cacheIdOf(id),
      null => throw FormatException('A ${dto.kind} update without a chat'),
    };
    return switch (dto.payload) {
      BackendPayloadDto$NewMessage(
        :final message,
        :final outgoing,
        :final mentionsMe,
        :final counters,
      ) =>
        SyncUpdate.newMessage(
          chat(),
          messageOf(message),
          preview: previewOf(message.content),
          outgoing: outgoing,
          clientMessageId: message.clientMessageId,
          mentionsMe: mentionsMe,
          unreadCount: counters?.unreadCount,
        ),
      BackendPayloadDto$EditMessage(:final message, :final reactions) =>
        SyncUpdate.editMessage(
          chat(),
          messageOf(
            message,
          ).withReactions(BackendReactionsAdapter.pictureOf(reactions)),
          preview: previewOf(message.content),
        ),
      BackendPayloadDto$MessageReactions(:final reactions) =>
        SyncUpdate.messageReactions(
          chat(),
          dto.messageId ??
              (throw const FormatException(
                'A message_reactions update without a message',
              )),
          BackendReactionsAdapter.pictureOf(reactions),
        ),
      BackendPayloadDto$DeleteMessages(
        :final ids,
        :final topChanged,
        :final newTop,
        :final counters,
      ) =>
        SyncUpdate.deleteMessages(
          chat(),
          ids,
          topChanged: topChanged,
          newTop: switch (newTop) {
            final top? => topOf(top),
            null => null,
          },
          unreadCount: counters?.unreadCount,
          unreadMentions: counters?.unreadMentions,
        ),
      BackendPayloadDto$ReadInbox(:final maxId, :final stillUnreadCount) =>
        SyncUpdate.readInbox(
          chat(),
          maxId: maxId,
          stillUnread: stillUnreadCount,
        ),
      BackendPayloadDto$ReadOutbox(:final maxId) => SyncUpdate.readOutbox(
        chat(),
        maxId: maxId,
      ),
      BackendPayloadDto$ChatSummary(:final dialog) => SyncUpdate.chatSummary(
        summaryOf(dialog),
      ),
      BackendPayloadDto$ChatRemoved() => SyncUpdate.chatRemoved(chat()),
      BackendPayloadDto$Draft(:final draft) => SyncUpdate.draft(
        chat(),
        switch (draft) {
          final draft? => draftOf(draft),
          null => null,
        },
      ),
      BackendPayloadDto$PinnedOrder(:final chatIds) => SyncUpdate.pinnedOrder([
        for (final id in chatIds) BackendChatDataSource.cacheIdOf(id),
      ]),
      BackendPayloadDto$Filters(:final filters) => SyncUpdate.filters(
        filtersOf(filters),
      ),
      BackendPayloadDto$NotifySettings(:final settings) =>
        SyncUpdate.notifySettings(const NotifySettingsCodec().decode(settings)),
      BackendPayloadDto$Unknown(:final kind) => SyncUpdate.unknown(kind),
    };
  }

  /// A chat list entry.
  ChatSummary summaryOf(BackendDialogDto dto) => ChatSummary(
    chat: BackendChatDataSource.cacheIdOf(dto.chatId),
    title: dto.title ?? 'Chat ${dto.chatId}',
    kind: switch (dto.kind) {
      0 => ChatKind.direct,
      1 => ChatKind.group,
      2 => ChatKind.channel,
      final kind => throw FormatException('A chat of kind $kind'),
    },
    peer: switch ((dto.kind, dto.peerId)) {
      (0, final id?) => UserId(id),
      _ => null,
    },
    avatarVersion: switch (dto.avatarUrl) {
      final url? => _fnv1a(url),
      null => null,
    },
    topMessage: switch (dto.topMessage) {
      final top? => topOf(top),
      null => null,
    },
    unreadCount: dto.unreadCount,
    unreadMentions: dto.unreadMentions,
    unreadReactions: dto.unreadReactions,
    readInboxMaxId: dto.readInboxMaxId,
    readOutboxMaxId: dto.readOutboxMaxId,
    markedUnread: dto.markedUnread,
    pinnedRank: dto.pinnedRank,
    folder: ChatFolder(dto.folder),
    draft: switch (dto.draft) {
      final draft? => draftOf(draft),
      null => null,
    },
    muted: switch (dto.mutedUntil) {
      final until? => _seconds(until).isAfter(now()),
      null => false,
    },
    contact: dto.contact,
    bot: dto.bot,
  );

  /// The user's chat filters, in order.
  ChatFilters filtersOf(List<BackendChatFilterDto> dtos) =>
      ChatFilters([for (final dto in dtos) filterOf(dto)]);

  /// One chat filter.
  ChatFilter filterOf(BackendChatFilterDto dto) => ChatFilter(
    id: ChatFilterId(dto.id),
    title: dto.title,
    kinds: dto.includeKinds.fold(
      ChatFilterKinds.none,
      (kinds, kind) => kinds | _kindOf(kind),
    ),
    excludeMuted: dto.excludeMuted,
    excludeRead: dto.excludeRead,
    excludeArchived: dto.excludeArchived,
    always: [for (final id in dto.always) BackendChatDataSource.cacheIdOf(id)],
    never: [for (final id in dto.never) BackendChatDataSource.cacheIdOf(id)],
    pinned: [for (final id in dto.pinned) BackendChatDataSource.cacheIdOf(id)],
  );

  static ChatFilterKinds _kindOf(BackendChatFilterKind kind) => switch (kind) {
    BackendChatFilterKind.contacts => ChatFilterKinds.contacts,
    BackendChatFilterKind.nonContacts => ChatFilterKinds.nonContacts,
    BackendChatFilterKind.groups => ChatFilterKinds.groups,
    BackendChatFilterKind.channels => ChatFilterKinds.channels,
    BackendChatFilterKind.bots => ChatFilterKinds.bots,
    BackendChatFilterKind.unknown => ChatFilterKinds.none,
  };

  /// A chat's top message.
  ChatTopMessage topOf(BackendTopMessageDto dto) => ChatTopMessage(
    id: dto.id,
    sender: _senderOf(dto.senderId),
    date: _seconds(dto.createdAt),
    preview: MessagePreview.text(dto.contentPreview),
    outgoing: dto.senderId == userId,
  );

  /// A draft.
  ChatDraft draftOf(BackendDraftDto dto) =>
      ChatDraft(text: RichText.plain(dto.text), date: _seconds(dto.date));

  /// A message as the message cache keeps it: the row the backend chat
  /// shows, encoded by [codec].
  CachedMessage messageOf(BackendMessageDto dto) {
    final createdAt = _seconds(dto.createdAt);
    return codec.encode(
      UserChatMessage(
        id: dto.id,
        sender: dto.extra?.legacySender ?? _senderOf(dto.senderId),
        createdAt: createdAt,
        updatedAt: _seconds(dto.updatedAt),
        // Receive fallback, as the chat's own fetch does.
        content: ChatBodyMarkdown.received(dto.content),
      ),
    );
  }

  /// What a chat list row shows of a message of [content]
  /// ([ChatMessagePreview]: its words as one line, inline styles kept, a
  /// lone sticker named by its emoji).
  static MessagePreview previewOf(String content) =>
      ChatMessagePreview.ofBody(content);

  // The sender's name as the backend chat shows it.
  static String _senderOf(int senderId) => 'user$senderId';

  static DateTime _seconds(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

  // A stable hash of [text] (FNV-1a folded to 24 bits, so every product
  // stays exact on the web's doubles): the same address gives the same
  // version on every run and device, which `String.hashCode` does not
  // promise.
  static int _fnv1a(String text) {
    var hash = 0x811c9dc5 & 0xffffff;
    for (final unit in utf8.encode(text)) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffff;
    }
    return hash;
  }
}
