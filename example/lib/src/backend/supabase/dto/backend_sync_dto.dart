// The demo backend's account sync answers, field for field as its SQL
// functions and Realtime send them (`example/supabase/README.md`, "Account
// sync"): snake_case keys, times as Unix seconds except the log row's `at`
// (an ISO timestamp). Decoding is generated and checked: a field missing or
// of the wrong type throws (`CheckedFromJsonException`), never a default.
// Keys the backend adds later are ignored.
//
// Nothing here means anything to the app: `BackendAdapter` maps these
// to the domain.

import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_settings_dto.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'backend_sync_dto.g.dart';

const JsonSerializable _$dto = JsonSerializable(
  fieldRename: FieldRename.snake,
  createToJson: false,
  checked: true,
);

// --- State and the log -------------------------------------------------------

/// `{ pts, date }`: a place in the user's log, `date` in Unix seconds.
@immutable
@_$dto
final class BackendStateDto {
  /// See the fields.
  const BackendStateDto({required this.pts, required this.date});

  /// Decodes an answer's `state` (or `get_state`'s whole answer).
  factory BackendStateDto.fromJson(Map<String, dynamic> json) =>
      _$BackendStateDtoFromJson(json);

  /// The cursor.
  final int pts;

  /// The server's time, in Unix seconds.
  final int date;
}

/// One row of `public.user_updates`, as `get_difference` lists it and as
/// Realtime sends its `INSERT` (with `user_id`, ignored here): one DTO for
/// both.
@immutable
@_$dto
final class BackendUpdateDto {
  /// See the fields.
  const BackendUpdateDto({
    required this.pts,
    required this.ptsCount,
    required this.kind,
    required this.payload,
    required this.at,
    this.chatId,
    this.messageId,
  });

  /// Decodes a log row.
  factory BackendUpdateDto.fromJson(Map<String, dynamic> json) =>
      _$BackendUpdateDtoFromJson(json);

  /// The cursor this row moved the user to.
  final int pts;

  /// How far it moved it.
  final int ptsCount;

  /// The kind's name on the wire; [payload] is decoded by it.
  final String kind;

  /// The chat, for an update of one.
  final int? chatId;

  /// The message the update is about, when one.
  final int? messageId;

  /// What changed, by [kind]. The row's `kind` is read with it.
  @JsonKey(readValue: _payloadWithKind)
  final BackendPayloadDto payload;

  /// When the row was written.
  final DateTime at;

  static Object? _payloadWithKind(Map<dynamic, dynamic> json, String key) =>
      switch (json[key]) {
        final Map<dynamic, dynamic> payload => <String, dynamic>{
          ...payload.cast<String, dynamic>(),
          _kindKey: json['kind'],
        },
        final other => other,
      };
}

/// `get_difference`'s answer.
@immutable
@_$dto
final class BackendDifferenceDto {
  /// See the fields.
  const BackendDifferenceDto({
    required this.updates,
    required this.state,
    required this.slice,
    required this.tooLong,
  });

  /// Decodes the answer.
  factory BackendDifferenceDto.fromJson(Map<String, dynamic> json) =>
      _$BackendDifferenceDtoFromJson(json);

  /// The rows after the asked cursor, oldest first.
  final List<BackendUpdateDto> updates;

  /// The present state, or the last listed one for a slice.
  final BackendStateDto state;

  /// Whether more rows follow [state].
  final bool slice;

  /// Whether the server cannot list the rows.
  final bool tooLong;
}

// --- Dialogs ----------------------------------------------------------------

/// `load_dialogs`'s answer.
@immutable
@_$dto
final class BackendDialogsDto {
  /// See the fields.
  const BackendDialogsDto({
    required this.dialogs,
    required this.state,
    this.nextPageToken,
  });

  /// Decodes the answer.
  factory BackendDialogsDto.fromJson(Map<String, dynamic> json) =>
      _$BackendDialogsDtoFromJson(json);

  /// The page, in list order.
  final List<BackendDialogDto> dialogs;

  /// The next page's token; null on the last page.
  final String? nextPageToken;

  /// The state of the same snapshot.
  final BackendStateDto state;
}

/// `get_peer_dialogs`'s answer.
@immutable
@_$dto
final class BackendPeerDialogsDto {
  /// See the fields.
  const BackendPeerDialogsDto({required this.dialogs, required this.state});

  /// Decodes the answer.
  factory BackendPeerDialogsDto.fromJson(Map<String, dynamic> json) =>
      _$BackendPeerDialogsDtoFromJson(json);

  /// The dialogs asked for that the user is in.
  final List<BackendDialogDto> dialogs;

  /// The state of the same snapshot.
  final BackendStateDto state;
}

/// One chat list entry (`load_dialogs`, `get_peer_dialogs`, a
/// `chat_summary` update).
@immutable
@_$dto
final class BackendDialogDto {
  /// See the fields.
  const BackendDialogDto({
    required this.chatId,
    required this.kind,
    required this.unreadCount,
    required this.unreadMentions,
    required this.readInboxMaxId,
    required this.readOutboxMaxId,
    required this.markedUnread,
    required this.folder,
    this.title,
    this.peerId,
    this.avatarUrl,
    this.topMessage,
    this.pinnedRank,
    this.mutedUntil,
    this.draft,
    this.unreadReactions = 0,
    this.contact = false,
    this.bot = false,
  });

  /// Decodes a dialog.
  factory BackendDialogDto.fromJson(Map<String, dynamic> json) =>
      _$BackendDialogDtoFromJson(json);

  /// The chat.
  final int chatId;

  /// `chats.kind`: 0 direct, 1 group, 2 channel.
  final int kind;

  /// The title (a direct chat's peer's name when it has none).
  final String? title;

  /// A direct chat's other member.
  final int? peerId;

  /// The picture's address.
  final String? avatarUrl;

  /// The newest message, or null for an empty chat.
  final BackendTopMessageDto? topMessage;

  /// The user's unread incoming messages, by the server's count.
  final int unreadCount;

  /// The unread ones that mention the user.
  final int unreadMentions;

  /// The user's messages with a reaction they have not seen; absent from a
  /// server before message reactions, read as 0.
  @JsonKey(defaultValue: 0)
  final int unreadReactions;

  /// The user's read mark.
  final int readInboxMaxId;

  /// The others' read mark of the user's messages.
  final int readOutboxMaxId;

  /// Whether the user marked the chat unread.
  final bool markedUnread;

  /// The pinned place, 0 on top; null when not pinned.
  final int? pinnedRank;

  /// 0 the main list, 1 the archive.
  final int folder;

  /// Until when the chat is muted, in Unix seconds; null when it is not.
  final int? mutedUntil;

  /// The user's draft in it.
  final BackendDraftDto? draft;

  /// Whether a direct chat's other member is the user's contact (the saved
  /// chat too); absent from a server before chat filters, read as false.
  @JsonKey(defaultValue: false)
  final bool contact;

  /// Whether a direct chat's other member is a bot; absent from a server
  /// before chat filters, read as false.
  @JsonKey(defaultValue: false)
  final bool bot;
}

// --- Chat filters --------------------------------------------------------------

/// A kind of chat a filter includes, as `include_kinds` names it.
@JsonEnum(fieldRename: FieldRename.snake)
enum BackendChatFilterKind {
  /// `contacts`.
  contacts,

  /// `non_contacts`.
  nonContacts,

  /// `groups`.
  groups,

  /// `channels`.
  channels,

  /// `bots`.
  bots,

  /// A kind this build does not know: passed over.
  unknown,
}

/// One chat filter (`get_chat_filters`, a `filters` update): `{ id, title,
/// include_kinds, exclude_muted, exclude_read, exclude_archived, always,
/// never, pinned }`, the sets as chat ids; `save_chat_filter` takes the same
/// object.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, checked: true)
final class BackendChatFilterDto {
  /// See the fields.
  const BackendChatFilterDto({
    required this.id,
    required this.title,
    required this.includeKinds,
    required this.excludeMuted,
    required this.excludeRead,
    required this.excludeArchived,
    required this.always,
    required this.never,
    required this.pinned,
  });

  /// Decodes a filter.
  factory BackendChatFilterDto.fromJson(Map<String, dynamic> json) =>
      _$BackendChatFilterDtoFromJson(json);

  /// The filter as `save_chat_filter` takes it.
  Map<String, dynamic> toJson() => _$BackendChatFilterDtoToJson(this);

  /// The filter's id among the user's.
  final int id;

  /// Its title.
  final String title;

  /// The kinds of chat it includes.
  @JsonKey(unknownEnumValue: BackendChatFilterKind.unknown)
  final List<BackendChatFilterKind> includeKinds;

  /// Whether it leaves muted chats out.
  final bool excludeMuted;

  /// Whether it leaves read chats out.
  final bool excludeRead;

  /// Whether it leaves archived chats out.
  final bool excludeArchived;

  /// The chats it always shows, besides [pinned].
  final List<int> always;

  /// The chats it never shows.
  final List<int> never;

  /// Its own pinned chats, top first.
  final List<int> pinned;
}

/// A chat's newest message as the list previews it (`chat_last_message`).
@immutable
@_$dto
final class BackendTopMessageDto {
  /// See the fields.
  const BackendTopMessageDto({
    required this.id,
    required this.senderId,
    required this.createdAt,
    required this.contentPreview,
  });

  /// Decodes a preview.
  factory BackendTopMessageDto.fromJson(Map<String, dynamic> json) =>
      _$BackendTopMessageDtoFromJson(json);

  /// The message.
  final int id;

  /// Who sent it.
  final int senderId;

  /// When, in Unix seconds.
  final int createdAt;

  /// Its text as the server previews it.
  final String contentPreview;
}

/// A draft with its date (Unix seconds).
@immutable
@_$dto
final class BackendDraftDto {
  /// See the fields.
  const BackendDraftDto({required this.text, required this.date});

  /// Decodes a draft.
  factory BackendDraftDto.fromJson(Map<String, dynamic> json) =>
      _$BackendDraftDtoFromJson(json);

  /// The unsent text.
  final String text;

  /// When it last changed.
  final int date;
}

// --- Messages and counters ---------------------------------------------------

/// A message as the Edge Functions and the log send it (`message_json`):
/// times in Unix seconds, empty text when deleted.
@immutable
@_$dto
final class BackendMessageDto {
  /// See the fields.
  const BackendMessageDto({
    required this.id,
    required this.senderId,
    required this.createdAt,
    required this.updatedAt,
    required this.flags,
    required this.content,
    this.extra,
    this.clientMessageId,
    this.reactions,
    this.contentOpened = false,
  });

  /// Decodes a message.
  factory BackendMessageDto.fromJson(Map<String, dynamic> json) =>
      _$BackendMessageDtoFromJson(json);

  /// The message's id in its chat.
  final int id;

  /// Who sent it.
  final int senderId;

  /// When it was sent, in Unix seconds.
  final int createdAt;

  /// When it last changed, in Unix seconds.
  final int updatedAt;

  /// `MessageFlags`; `0x0002` is deleted.
  final int flags;

  /// The markdown body.
  final String content;

  /// What the server keeps beside the body; the shipped history names its
  /// author here.
  final BackendMessageExtraDto? extra;

  /// The sending device's id of it.
  final String? clientMessageId;

  /// Its reactions as the user sees them, in the answers of `load_messages`
  /// and `changes_since`; null for none, and in the log, whose payloads carry
  /// them beside the message.
  final BackendReactionsDto? reactions;

  /// Whether its voice or round video was opened, as the user is told of it,
  /// in the same answers; absent in the log, which carries it beside the
  /// message, and from a server before opened content, read as false.
  @JsonKey(defaultValue: false)
  final bool contentOpened;
}

/// The part of a message's `extra` the app reads.
@immutable
@_$dto
final class BackendMessageExtraDto {
  /// See the fields.
  const BackendMessageExtraDto({this.legacySender});

  /// Decodes the part read.
  factory BackendMessageExtraDto.fromJson(Map<String, dynamic> json) =>
      _$BackendMessageExtraDtoFromJson(json);

  /// The author's name in the shipped history.
  final String? legacySender;
}

// --- Reactions -----------------------------------------------------------------

/// A message's reactions as the user sees them (`message_reactions_json`).
/// Each reaction is its content key's encoded text.
@immutable
@_$dto
final class BackendReactionsDto {
  /// See the fields.
  const BackendReactionsDto({
    required this.counts,
    required this.recent,
    required this.canSeeList,
  });

  /// Decodes a picture.
  factory BackendReactionsDto.fromJson(Map<String, dynamic> json) =>
      _$BackendReactionsDtoFromJson(json);

  /// Each reaction on the message, in the server's order.
  final List<BackendReactionCountDto> counts;

  /// The last few reactors, the newest last.
  final List<BackendReactorDto> recent;

  /// Whether the user may read the list of reactors.
  final bool canSeeList;
}

/// One reaction of a picture.
@immutable
@_$dto
final class BackendReactionCountDto {
  /// See the fields.
  const BackendReactionCountDto({
    required this.reaction,
    required this.count,
    this.chosenOrder,
  });

  /// Decodes a count.
  factory BackendReactionCountDto.fromJson(Map<String, dynamic> json) =>
      _$BackendReactionCountDtoFromJson(json);

  /// The reaction.
  final String reaction;

  /// How many chose it.
  final int count;

  /// Its place among the user's own; null when it is not theirs.
  final int? chosenOrder;
}

/// One user's reaction.
@immutable
@_$dto
final class BackendReactorDto {
  /// See the fields.
  const BackendReactorDto({
    required this.userId,
    required this.reaction,
    required this.date,
    required this.unread,
    required this.mine,
  });

  /// Decodes a reactor.
  factory BackendReactorDto.fromJson(Map<String, dynamic> json) =>
      _$BackendReactorDtoFromJson(json);

  /// Who reacted.
  final int userId;

  /// With what.
  final String reaction;

  /// When, in Unix seconds.
  final int date;

  /// Whether it is on the user's message and they have not seen it.
  final bool unread;

  /// Whether it is the user's.
  final bool mine;
}

/// `get_message_reactors`'s answer.
@immutable
@_$dto
final class BackendReactorsPageDto {
  /// See the fields.
  const BackendReactorsPageDto({
    required this.reactors,
    required this.total,
    this.nextCursor,
  });

  /// Decodes a page.
  factory BackendReactorsPageDto.fromJson(Map<String, dynamic> json) =>
      _$BackendReactorsPageDtoFromJson(json);

  /// The page's, the newest first.
  final List<BackendReactorDto> reactors;

  /// How many the list holds under the filter asked with.
  final int total;

  /// What asks for the next page; null on the last.
  final String? nextCursor;
}

/// `get_reaction_rules`'s answer: what the user may do with reactions in a
/// chat.
@immutable
@_$dto
final class BackendReactionRulesDto {
  /// See the fields.
  const BackendReactionRulesDto({
    required this.mode,
    required this.list,
    required this.ownLimit,
    required this.distinctLimit,
    required this.custom,
    required this.canReact,
  });

  /// Decodes the rules.
  factory BackendReactionRulesDto.fromJson(Map<String, dynamic> json) =>
      _$BackendReactionRulesDtoFromJson(json);

  /// `all`, `list` or `none`.
  final String mode;

  /// The reactions a `list` allows, in its order.
  final List<String> list;

  /// How many reactions one user may have on a message.
  final int ownLimit;

  /// How many different ones a message may have.
  final int distinctLimit;

  /// Whether the user may choose a custom emoji.
  final bool custom;

  /// Whether the user may react.
  final bool canReact;
}

/// The user's counters in a chat after an update.
@immutable
@_$dto
final class BackendCountersDto {
  /// See the fields.
  const BackendCountersDto({
    required this.unreadCount,
    required this.unreadMentions,
    required this.readInboxMaxId,
    required this.readOutboxMaxId,
  });

  /// Decodes counters.
  factory BackendCountersDto.fromJson(Map<String, dynamic> json) =>
      _$BackendCountersDtoFromJson(json);

  /// Unread incoming messages.
  final int unreadCount;

  /// Unread mentions.
  final int unreadMentions;

  /// The user's read mark.
  final int readInboxMaxId;

  /// The others' read mark of the user's messages.
  final int readOutboxMaxId;
}

/// `join_demo`'s answer.
@immutable
@_$dto
final class BackendJoinDto {
  /// See the fields.
  const BackendJoinDto({required this.userId, required this.state});

  /// Decodes the answer.
  factory BackendJoinDto.fromJson(Map<String, dynamic> json) =>
      _$BackendJoinDtoFromJson(json);

  /// The demo user the Auth user is bound to.
  final int userId;

  /// The user's state.
  final BackendStateDto state;
}

// --- Payloads, by kind --------------------------------------------------------

const String _kindKey = r'$kind';

/// A log row's `payload`, by the row's `kind`. A kind this build does not
/// know decodes as [BackendPayloadDto$Unknown]: its row still moves the
/// cursor.
@immutable
sealed class BackendPayloadDto {
  const BackendPayloadDto();

  /// Decodes [json], which carries the row's kind beside the payload's
  /// keys.
  factory BackendPayloadDto.fromJson(Map<String, dynamic> json) =>
      switch (json[_kindKey]) {
        'new_message' => BackendPayloadDto$NewMessage.fromJson(json),
        'edit_message' => BackendPayloadDto$EditMessage.fromJson(json),
        'delete_messages' => BackendPayloadDto$DeleteMessages.fromJson(json),
        'message_reactions' => BackendPayloadDto$MessageReactions.fromJson(
          json,
        ),
        'content_opened' => BackendPayloadDto$ContentOpened.fromJson(json),
        'read_inbox' => BackendPayloadDto$ReadInbox.fromJson(json),
        'read_outbox' => BackendPayloadDto$ReadOutbox.fromJson(json),
        'chat_summary' => BackendPayloadDto$ChatSummary.fromJson(json),
        'chat_removed' => const BackendPayloadDto$ChatRemoved(),
        'draft' => BackendPayloadDto$Draft.fromJson(json),
        'pinned_order' => BackendPayloadDto$PinnedOrder.fromJson(json),
        'filters' => BackendPayloadDto$Filters.fromJson(json),
        'notify_settings' => BackendPayloadDto$NotifySettings.fromJson(json),
        final String kind => BackendPayloadDto$Unknown(kind),
        final kind => throw FormatException('A log row of kind $kind'),
      };
}

/// `new_message`.
@_$dto
final class BackendPayloadDto$NewMessage extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$NewMessage({
    required this.message,
    required this.outgoing,
    required this.mentionsMe,
    this.counters,
  });

  /// Decodes the payload.
  factory BackendPayloadDto$NewMessage.fromJson(Map<String, dynamic> json) =>
      _$BackendPayloadDto$NewMessageFromJson(json);

  /// The message.
  final BackendMessageDto message;

  /// Whether the user sent it.
  final bool outgoing;

  /// Whether it mentions the user.
  final bool mentionsMe;

  /// The user's counters after it.
  final BackendCountersDto? counters;
}

/// `edit_message`.
@_$dto
final class BackendPayloadDto$EditMessage extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$EditMessage({
    required this.message,
    this.reactions,
    this.contentOpened = false,
  });

  /// Decodes the payload.
  factory BackendPayloadDto$EditMessage.fromJson(Map<String, dynamic> json) =>
      _$BackendPayloadDto$EditMessageFromJson(json);

  /// The message as it is now.
  final BackendMessageDto message;

  /// Its reactions now; null for none, and from a server before message
  /// reactions.
  final BackendReactionsDto? reactions;

  /// Whether its voice or round video was opened; absent from a server before
  /// opened content, read as false.
  @JsonKey(defaultValue: false)
  final bool contentOpened;
}

/// `content_opened`.
@_$dto
final class BackendPayloadDto$ContentOpened extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$ContentOpened({required this.ids});

  /// Decodes the payload.
  factory BackendPayloadDto$ContentOpened.fromJson(Map<String, dynamic> json) =>
      _$BackendPayloadDto$ContentOpenedFromJson(json);

  /// The messages opened, new to the user.
  final List<int> ids;
}

/// `message_reactions`.
@_$dto
final class BackendPayloadDto$MessageReactions extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$MessageReactions({this.reactions});

  /// Decodes the payload.
  factory BackendPayloadDto$MessageReactions.fromJson(
    Map<String, dynamic> json,
  ) => _$BackendPayloadDto$MessageReactionsFromJson(json);

  /// The reactions of the row's message now, or null for none.
  final BackendReactionsDto? reactions;
}

/// `delete_messages`.
@_$dto
final class BackendPayloadDto$DeleteMessages extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$DeleteMessages({
    required this.ids,
    required this.topChanged,
    this.newTop,
    this.counters,
  });

  /// Decodes the payload.
  factory BackendPayloadDto$DeleteMessages.fromJson(
    Map<String, dynamic> json,
  ) => _$BackendPayloadDto$DeleteMessagesFromJson(json);

  /// The messages deleted.
  final List<int> ids;

  /// Whether the chat's top message was one of them.
  final bool topChanged;

  /// The chat's preview after the delete; null when none is left.
  final BackendTopMessageDto? newTop;

  /// The user's counters after it.
  final BackendCountersDto? counters;
}

/// `read_inbox`.
@_$dto
final class BackendPayloadDto$ReadInbox extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$ReadInbox({
    required this.maxId,
    required this.stillUnreadCount,
  });

  /// Decodes the payload.
  factory BackendPayloadDto$ReadInbox.fromJson(Map<String, dynamic> json) =>
      _$BackendPayloadDto$ReadInboxFromJson(json);

  /// The new read mark.
  final int maxId;

  /// The incoming messages still unread.
  final int stillUnreadCount;
}

/// `read_outbox`.
@_$dto
final class BackendPayloadDto$ReadOutbox extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$ReadOutbox({required this.maxId});

  /// Decodes the payload.
  factory BackendPayloadDto$ReadOutbox.fromJson(Map<String, dynamic> json) =>
      _$BackendPayloadDto$ReadOutboxFromJson(json);

  /// The others' new read mark of the user's messages.
  final int maxId;
}

/// `chat_summary`.
@_$dto
final class BackendPayloadDto$ChatSummary extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$ChatSummary({required this.dialog});

  /// Decodes the payload.
  factory BackendPayloadDto$ChatSummary.fromJson(Map<String, dynamic> json) =>
      _$BackendPayloadDto$ChatSummaryFromJson(json);

  /// The chat as it is now.
  final BackendDialogDto dialog;
}

/// `chat_removed`: nothing but the row's chat.
final class BackendPayloadDto$ChatRemoved extends BackendPayloadDto {
  /// The payload.
  const BackendPayloadDto$ChatRemoved();
}

/// `draft`.
@_$dto
final class BackendPayloadDto$Draft extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$Draft({this.draft});

  /// Decodes the payload.
  factory BackendPayloadDto$Draft.fromJson(Map<String, dynamic> json) =>
      _$BackendPayloadDto$DraftFromJson(json);

  /// The draft now, or null for none.
  final BackendDraftDto? draft;
}

/// `pinned_order`.
@_$dto
final class BackendPayloadDto$PinnedOrder extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$PinnedOrder({required this.chatIds});

  /// Decodes the payload.
  factory BackendPayloadDto$PinnedOrder.fromJson(Map<String, dynamic> json) =>
      _$BackendPayloadDto$PinnedOrderFromJson(json);

  /// The pinned chats, top first.
  final List<int> chatIds;
}

/// `filters`.
@_$dto
final class BackendPayloadDto$Filters extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$Filters({required this.filters});

  /// Decodes the payload.
  factory BackendPayloadDto$Filters.fromJson(Map<String, dynamic> json) =>
      _$BackendPayloadDto$FiltersFromJson(json);

  /// The user's filters now, all of them, in order.
  final List<BackendChatFilterDto> filters;
}

/// `notify_settings`: the account's notification settings per kind of
/// chat after a change (no chat).
@_$dto
final class BackendPayloadDto$NotifySettings extends BackendPayloadDto {
  /// See the fields.
  const BackendPayloadDto$NotifySettings({required this.settings});

  /// Decodes the payload.
  factory BackendPayloadDto$NotifySettings.fromJson(
    Map<String, dynamic> json,
  ) => _$BackendPayloadDto$NotifySettingsFromJson(json);

  /// The settings now.
  final BackendNotifySettingsDto settings;
}

/// A kind this build does not know.
final class BackendPayloadDto$Unknown extends BackendPayloadDto {
  /// The payload of [kind].
  const BackendPayloadDto$Unknown(this.kind);

  /// The kind's name on the wire.
  final String kind;
}
