// The backend's presence answers and broadcast events, field for field as
// its SQL functions send them: snake_case keys, times in Unix milliseconds,
// checked decoding.

import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'backend_presence_dto.g.dart';

const JsonSerializable _$dto = JsonSerializable(
  fieldRename: FieldRename.snake,
  createToJson: false,
  checked: true,
);

/// What a status row tells of a user.
@JsonEnum(fieldRename: FieldRename.snake)
enum BackendStatusKind {
  /// `online`, with `until`.
  online,

  /// `offline`, with `last_seen`.
  offline,

  /// `recently`.
  recently,

  /// `within_week`.
  withinWeek,

  /// `within_month`.
  withinMonth,

  /// `long_ago`.
  longAgo,

  /// A kind this build does not know: passed over.
  unknown,
}

/// A user's status: a `status` event, or a row of `get_statuses`.
@immutable
@_$dto
final class BackendStatusDto {
  /// See the fields.
  const BackendStatusDto({
    required this.userId,
    required this.kind,
    this.until,
    this.lastSeen,
  });

  /// Decodes a status.
  factory BackendStatusDto.fromJson(Map<String, dynamic> json) =>
      _$BackendStatusDtoFromJson(json);

  /// The user.
  final int userId;

  /// What is told of them.
  @JsonKey(unknownEnumValue: BackendStatusKind.unknown)
  final BackendStatusKind kind;

  /// The end of an online window.
  final int? until;

  /// When an offline user was last seen.
  final int? lastSeen;
}

/// A member's send action in a chat: an `action` event.
@immutable
@_$dto
final class BackendChatActionDto {
  /// See the fields.
  const BackendChatActionDto({
    required this.chatId,
    required this.userId,
    required this.name,
    this.kind,
  });

  /// Decodes an event's payload.
  factory BackendChatActionDto.fromJson(Map<String, dynamic> json) =>
      _$BackendChatActionDtoFromJson(json);

  /// The chat.
  final int chatId;

  /// Who acts.
  final int userId;

  /// Their name.
  final String name;

  /// What they do; null when they stopped.
  final String? kind;
}

/// `update_status`'s answer.
@immutable
@_$dto
final class BackendServerTimeDto {
  /// See the fields.
  const BackendServerTimeDto({required this.serverTime});

  /// Decodes the answer.
  factory BackendServerTimeDto.fromJson(Map<String, dynamic> json) =>
      _$BackendServerTimeDtoFromJson(json);

  /// The server's time.
  final int serverTime;
}

/// `get_chat_online`'s answer.
@immutable
@_$dto
final class BackendChatOnlineDto {
  /// See the fields.
  const BackendChatOnlineDto({required this.members, required this.online});

  /// Decodes the answer.
  factory BackendChatOnlineDto.fromJson(Map<String, dynamic> json) =>
      _$BackendChatOnlineDtoFromJson(json);

  /// How many members the chat has.
  final int members;

  /// How many of them are online.
  final int online;
}
