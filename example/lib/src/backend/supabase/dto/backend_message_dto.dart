// The backend's message functions' answers (`load_chat`, `load_messages`,
// `changes_since`, `send_message`, `edit_message`, `get_read_state`), field
// for field as they send them: snake_case keys, checked decoding, as the
// account sync's. Only what the app reads is declared; the rest is ignored.
//
// A message is the same object in every answer and in the account sync's log
// ([BackendMessageDto]): the functions (`rowToMessageJson`) and the database
// (`message_json`) both send its times as Unix seconds.

import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_sync_dto.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'backend_message_dto.g.dart';

const JsonSerializable _$dto = JsonSerializable(
  fieldRename: FieldRename.snake,
  createToJson: false,
  checked: true,
);

/// `load_chat`'s answer: `{ chat }`.
@immutable
@_$dto
final class BackendLoadedChatDto {
  /// See the fields.
  const BackendLoadedChatDto({required this.chat});

  /// Decodes the answer.
  factory BackendLoadedChatDto.fromJson(Map<String, dynamic> json) =>
      _$BackendLoadedChatDtoFromJson(json);

  /// The chat.
  final BackendChatEntryDto chat;
}

/// The part of a chat entry the app reads.
@immutable
@_$dto
final class BackendChatEntryDto {
  /// See the fields.
  const BackendChatEntryDto({this.lastMessage});

  /// Decodes an entry.
  factory BackendChatEntryDto.fromJson(Map<String, dynamic> json) =>
      _$BackendChatEntryDtoFromJson(json);

  /// The newest message; null for an empty chat.
  final BackendLastMessageDto? lastMessage;
}

/// The part of a chat entry's newest message the app reads.
@immutable
@_$dto
final class BackendLastMessageDto {
  /// See the fields.
  const BackendLastMessageDto({required this.id});

  /// Decodes the part read.
  factory BackendLastMessageDto.fromJson(Map<String, dynamic> json) =>
      _$BackendLastMessageDtoFromJson(json);

  /// The message's id in its chat.
  final int id;
}

/// `load_messages`'s answer: a range of a chat's history and where the
/// history ends.
@immutable
@_$dto
final class BackendMessagesDto {
  /// See the fields.
  const BackendMessagesDto({
    required this.messages,
    required this.hasOlder,
    required this.hasNewer,
    this.oldestId,
    this.newestId,
  });

  /// Decodes the answer.
  factory BackendMessagesDto.fromJson(Map<String, dynamic> json) =>
      _$BackendMessagesDtoFromJson(json);

  /// The range's messages, oldest first, the deleted ones flagged.
  final List<BackendMessageDto> messages;

  /// Whether the chat has messages below the asked range.
  final bool hasOlder;

  /// Whether the chat has messages above it.
  final bool hasNewer;

  /// The chat's oldest message; null for an empty chat.
  final int? oldestId;

  /// The chat's newest message; null for an empty chat.
  final int? newestId;
}

/// `changes_since`'s answer.
@immutable
@_$dto
final class BackendChangesDto {
  /// See the fields.
  const BackendChangesDto({
    required this.changes,
    required this.cursor,
    required this.tooFar,
  });

  /// Decodes the answer.
  factory BackendChangesDto.fromJson(Map<String, dynamic> json) =>
      _$BackendChangesDtoFromJson(json);

  /// The changes, oldest first; none when [tooFar].
  final List<BackendChangeDto> changes;

  /// The cursor to ask from next time, opaque.
  final String cursor;

  /// Whether the server cannot list the changes (no cursor, one older than
  /// its retention, too many).
  final bool tooFar;
}

/// One change: `{ id, deleted: true }`, or `{ id, deleted: false, message }`.
@immutable
@_$dto
final class BackendChangeDto {
  /// See the fields.
  const BackendChangeDto({
    required this.id,
    required this.deleted,
    this.message,
  });

  /// Decodes a change.
  factory BackendChangeDto.fromJson(Map<String, dynamic> json) =>
      _$BackendChangeDtoFromJson(json);

  /// The message changed.
  final int id;

  /// Whether it is gone.
  final bool deleted;

  /// The message as it is now, when not [deleted].
  final BackendMessageDto? message;
}

/// `send_message`'s and `edit_message`'s answer: `{ message }`.
@immutable
@_$dto
final class BackendStoredMessageDto {
  /// See the fields.
  const BackendStoredMessageDto({required this.message});

  /// Decodes the answer.
  factory BackendStoredMessageDto.fromJson(Map<String, dynamic> json) =>
      _$BackendStoredMessageDtoFromJson(json);

  /// The message as the server stored it.
  final BackendMessageDto message;
}

/// `get_read_state`'s answer.
@immutable
@_$dto
final class BackendReadStateDto {
  /// See the fields.
  const BackendReadStateDto({this.lastReadMessageId});

  /// Decodes the answer.
  factory BackendReadStateDto.fromJson(Map<String, dynamic> json) =>
      _$BackendReadStateDtoFromJson(json);

  /// The user's read mark; null before the first.
  final int? lastReadMessageId;
}
