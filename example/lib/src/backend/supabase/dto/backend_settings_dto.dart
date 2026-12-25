// The user's settings on the backend, field for field: the notification
// settings its RPCs answer and its log carries, and the patches a chat's
// settings take. snake_case keys, times in Unix seconds, checked decoding.

import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'backend_settings_dto.g.dart';

const JsonSerializable _$answer = JsonSerializable(
  fieldRename: FieldRename.snake,
  createToJson: false,
  checked: true,
);

const JsonSerializable _$request = JsonSerializable(
  fieldRename: FieldRename.snake,
  createFactory: false,
);

/// The account's notification settings by kind of chat: what the settings
/// RPCs answer, and a `notify_settings` update's `settings`. The server
/// always sends the three kinds.
@immutable
@_$answer
final class BackendNotifySettingsDto {
  /// See the fields.
  const BackendNotifySettingsDto({
    required this.direct,
    required this.group,
    required this.channel,
  });

  /// Decodes the settings.
  factory BackendNotifySettingsDto.fromJson(Map<String, dynamic> json) =>
      _$BackendNotifySettingsDtoFromJson(json);

  /// Direct chats'.
  final BackendKindNotifySettingsDto direct;

  /// Groups'.
  final BackendKindNotifySettingsDto group;

  /// Channels'.
  final BackendKindNotifySettingsDto channel;
}

/// One kind of chat's notification settings.
@immutable
@_$answer
final class BackendKindNotifySettingsDto {
  /// See the fields.
  const BackendKindNotifySettingsDto({required this.preview, this.mutedUntil});

  /// Decodes one kind's settings.
  factory BackendKindNotifySettingsDto.fromJson(Map<String, dynamic> json) =>
      _$BackendKindNotifySettingsDtoFromJson(json);

  /// Until when the kind is muted; null when it is not.
  final int? mutedUntil;

  /// Whether a notification shows the message.
  final bool preview;
}

/// A change of the user's settings of one chat, as `update_chat_settings`
/// takes it: only the key changed.
@immutable
sealed class BackendChatSettingsDto {
  const BackendChatSettingsDto._();

  /// See [BackendChatSettingsDto$MarkedUnread].
  const factory BackendChatSettingsDto.markedUnread({
    required bool markedUnread,
  }) = BackendChatSettingsDto$MarkedUnread;

  /// See [BackendChatSettingsDto$MutedUntil].
  const factory BackendChatSettingsDto.mutedUntil({required int? mutedUntil}) =
      BackendChatSettingsDto$MutedUntil;

  /// See [BackendChatSettingsDto$Folder].
  const factory BackendChatSettingsDto.folder({required int folder}) =
      BackendChatSettingsDto$Folder;

  /// The `p_settings` of the change.
  Map<String, dynamic> toJson();
}

/// `{ marked_unread }`.
@_$request
final class BackendChatSettingsDto$MarkedUnread extends BackendChatSettingsDto {
  /// See the fields.
  const BackendChatSettingsDto$MarkedUnread({required this.markedUnread})
    : super._();

  /// Whether the user marked the chat unread.
  final bool markedUnread;

  @override
  Map<String, dynamic> toJson() =>
      _$BackendChatSettingsDto$MarkedUnreadToJson(this);
}

/// `{ muted_until }`.
@_$request
final class BackendChatSettingsDto$MutedUntil extends BackendChatSettingsDto {
  /// See the fields.
  const BackendChatSettingsDto$MutedUntil({required this.mutedUntil})
    : super._();

  /// Until when the chat is muted; null, sent as it is, unmutes it.
  final int? mutedUntil;

  @override
  Map<String, dynamic> toJson() =>
      _$BackendChatSettingsDto$MutedUntilToJson(this);
}

/// `{ folder }`.
@_$request
final class BackendChatSettingsDto$Folder extends BackendChatSettingsDto {
  /// See the fields.
  const BackendChatSettingsDto$Folder({required this.folder}) : super._();

  /// 0 the main list, 1 the archive.
  final int folder;

  @override
  Map<String, dynamic> toJson() => _$BackendChatSettingsDto$FolderToJson(this);
}
