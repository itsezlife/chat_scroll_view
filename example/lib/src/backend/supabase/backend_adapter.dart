import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/supabase/account_session_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_reactions_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_message_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_presence_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_settings_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_sync_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/legacy_senders.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message_preview.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:content_model/content_model.dart';

/// The backend's DTOs as the domain: fields to fields, nothing decoded here.
/// An instance maps the account sync's, for the user [userId]; the static
/// members map what is the same for every user. `BackendRequestAdapter` is
/// the other way.
///
/// What the wire does not carry is derived, never computed from counters:
///
/// | Domain | From |
/// | --- | --- |
/// | a chat's id | [ChatId.ofBackend], the message cache's key of the backend chat |
/// | a message's row | the message the chat would show, in the cache's body form ([codec]) |
/// | a preview | the message's body through `ChatMessagePreview` (one line, inline styles kept, a lone sticker named by its emoji); the chat list's top: the server's `content_preview` as words |
/// | outgoing | the sender is [userId] (a new message: the server's `outgoing`) |
/// | muted | `muted_until` after [now] |
/// | avatar version | a hash of the picture's address: a new picture is a new address |
/// | a message's reactions | the update's picture ([BackendReactionsAdapter]); a new message has none |
/// | whether a message was opened | the answer's `content_opened`, in an edit beside the message; a new message was not |
/// | the counters of an update | its `counters`, as the server counted them |
/// | a chat filter's kinds | `include_kinds`, a kind this build does not know passed over |
final class BackendAdapter {
  /// The adapter of [userId]'s updates.
  const BackendAdapter({
    required this.userId,
    required this.describe,
    this.codec = const ChatMessageCacheCodec(),
    this.now = _utcNow,
  });

  /// The device's demo user.
  final int userId;

  /// What the app knows of a piece of content: a message that is a lone
  /// sticker or GIF previews as one.
  final DescribeContent describe;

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
      final id? => ChatId.ofBackend(id),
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
      BackendPayloadDto$EditMessage(
        :final message,
        :final reactions,
        :final contentOpened,
      ) =>
        SyncUpdate.editMessage(
          chat(),
          codec.encode(
            rowOf(
              message,
              contentOpened: contentOpened,
            ).withReactions(BackendReactionsAdapter.pictureOf(reactions)),
          ),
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
      BackendPayloadDto$ContentOpened(:final ids) => SyncUpdate.contentOpened(
        chat(),
        ids,
        at: dto.at.toUtc(),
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
        for (final id in chatIds) ChatId.ofBackend(id),
      ]),
      BackendPayloadDto$Filters(:final filters) => SyncUpdate.filters(
        filtersOf(filters),
      ),
      BackendPayloadDto$NotifySettings(:final settings) =>
        SyncUpdate.notifySettings(notifySettingsOf(settings)),
      BackendPayloadDto$Unknown(:final kind) => SyncUpdate.unknown(kind),
    };
  }

  /// A chat list entry.
  ChatSummary summaryOf(BackendDialogDto dto) => ChatSummary(
    chat: ChatId.ofBackend(dto.chatId),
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
    always: [for (final id in dto.always) ChatId.ofBackend(id)],
    never: [for (final id in dto.never) ChatId.ofBackend(id)],
    pinned: [for (final id in dto.pinned) ChatId.ofBackend(id)],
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
    sender: AccountSession$Supabase.nameOf(dto.senderId),
    date: _seconds(dto.createdAt),
    preview: MessagePreview.text(dto.contentPreview),
    outgoing: dto.senderId == userId,
  );

  /// A draft.
  ChatDraft draftOf(BackendDraftDto dto) =>
      ChatDraft(text: RichText.plain(dto.text), date: _seconds(dto.date));

  /// A message as the message cache keeps it: its row ([rowOf]) encoded by
  /// [codec].
  CachedMessage messageOf(BackendMessageDto dto) => codec.encode(rowOf(dto));

  /// What a chat list row shows of a message of [content]
  /// ([ChatMessagePreview]: its words as one line, inline styles kept, a
  /// lone sticker named by its emoji).
  MessagePreview previewOf(String content) =>
      ChatMessagePreview.ofBody(content, describe: describe);

  // --- Messages ------------------------------------------------------------

  /// The row a chat shows of a message; [contentOpened] where that is told
  /// beside it.
  static ChatMessage$User rowOf(
    BackendMessageDto dto, {
    bool contentOpened = false,
  }) => ChatMessage$User(
    id: dto.id,
    sender:
        dto.extra?.legacySender ?? AccountSession$Supabase.nameOf(dto.senderId),
    senderId: _senderIdOf(dto),
    createdAt: _seconds(dto.createdAt),
    updatedAt: _seconds(dto.updatedAt),
    // Receive fallback: a stored body with no link-class entity is detected
    // here, once, when the message model is made.
    content: ChatBodyMarkdown.received(dto.content),
    reactions: BackendReactionsAdapter.pictureOf(dto.reactions),
    contentOpened: contentOpened || dto.contentOpened,
  );

  // Who a row is from. A row of the imported discussion names its author and
  // is filed under the one user the import ran as: it is that user's only
  // when the author stands for them ([LegacySenders]), and nobody
  // known's otherwise.
  static UserId? _senderIdOf(BackendMessageDto dto) =>
      switch (dto.extra?.legacySender) {
        final author? when !LegacySenders.areTheImporter(author) => null,
        _ => UserId(dto.senderId),
      };

  /// The rows of a range of a chat's history. A message the server keeps as
  /// a tombstone is left out: an id missing from a range is a delete, as
  /// [changesOf] tells it.
  static List<ChatMessage$User> rowsOf(BackendMessagesDto dto) => [
    for (final message in dto.messages)
      if (!_isTombstone(message)) rowOf(message),
  ];

  /// What changed in a chat, its messages as the message cache keeps them.
  static MessageChanges changesOf(BackendChangesDto dto) => dto.tooFar
      ? MessageChanges.tooFar(cursor: dto.cursor)
      : MessageChanges.since([
          for (final change in dto.changes) _changeOf(change),
        ], cursor: dto.cursor);

  static MessageChange _changeOf(BackendChangeDto dto) =>
      switch ((dto.deleted, dto.message)) {
        (true, _) => MessageChange.delete(dto.id),
        (false, final message?) when _isTombstone(message) =>
          MessageChange.delete(dto.id),
        (false, final message?) => MessageChange.upsert(
          const ChatMessageCacheCodec().encode(rowOf(message)),
        ),
        (false, null) => throw FormatException(
          'A change of the message ${dto.id} without it',
        ),
      };

  // `MessageFlags.DELETED`.
  static bool _isTombstone(BackendMessageDto dto) => dto.flags & 0x0002 != 0;

  // --- Presence ------------------------------------------------------------

  /// A user's status; null for a kind this build does not know, and for one
  /// without the time it needs.
  static (UserId, UserStatus)? statusOf(BackendStatusDto dto) {
    final status = switch (dto) {
      BackendStatusDto(kind: BackendStatusKind.online, :final until?) =>
        UserStatus.online(_milliseconds(until)),
      BackendStatusDto(kind: BackendStatusKind.offline, :final lastSeen?) =>
        UserStatus.offline(_milliseconds(lastSeen)),
      BackendStatusDto(kind: BackendStatusKind.recently) =>
        const UserStatus.recently(),
      BackendStatusDto(kind: BackendStatusKind.withinWeek) =>
        const UserStatus.withinWeek(),
      BackendStatusDto(kind: BackendStatusKind.withinMonth) =>
        const UserStatus.withinMonth(),
      BackendStatusDto(kind: BackendStatusKind.longAgo) =>
        const UserStatus.longAgo(),
      BackendStatusDto(
        kind: BackendStatusKind.online ||
            BackendStatusKind.offline ||
            BackendStatusKind.unknown,
      ) =>
        null,
    };
    return switch (status) {
      final status? => (UserId(dto.userId), status),
      null => null,
    };
  }

  /// A member's send action, or its cancel.
  static PresenceSignal actionOf(BackendChatActionDto dto) {
    final chat = ChatId.ofBackend(dto.chatId);
    final user = UserId(dto.userId);
    return switch (dto.kind) {
      final kind? => PresenceSignal.action(
        SendAction(
          chat: chat,
          user: user,
          name: dto.name,
          kind: SendActionKind.fromValue(kind),
        ),
      ),
      null => PresenceSignal.cancel(chat, user),
    };
  }

  /// A chat's members and how many are online.
  static ChatOnline onlineOf(BackendChatOnlineDto dto) =>
      ChatOnline(members: dto.members, online: dto.online);

  /// The server's time.
  static DateTime timeOf(BackendServerTimeDto dto) =>
      _milliseconds(dto.serverTime);

  // --- Notification settings -----------------------------------------------

  /// The account's notification settings.
  static AccountNotifySettings notifySettingsOf(BackendNotifySettingsDto dto) =>
      AccountNotifySettings(
        direct: _kindSettingsOf(dto.direct),
        group: _kindSettingsOf(dto.group),
        channel: _kindSettingsOf(dto.channel),
      );

  static KindNotifySettings _kindSettingsOf(BackendKindNotifySettingsDto dto) =>
      KindNotifySettings(
        mute: switch (dto.mutedUntil) {
          final until? => ChatMute.until(_seconds(until)),
          null => const ChatMute.off(),
        },
        preview: dto.preview,
      );

  // --- Times ---------------------------------------------------------------

  static DateTime _milliseconds(int milliseconds) =>
      DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);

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
