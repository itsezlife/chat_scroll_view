// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backend_settings_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BackendNotifySettingsDto _$BackendNotifySettingsDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendNotifySettingsDto', json, ($checkedConvert) {
  final val = BackendNotifySettingsDto(
    direct: $checkedConvert(
      'direct',
      (v) => BackendKindNotifySettingsDto.fromJson(v as Map<String, dynamic>),
    ),
    group: $checkedConvert(
      'group',
      (v) => BackendKindNotifySettingsDto.fromJson(v as Map<String, dynamic>),
    ),
    channel: $checkedConvert(
      'channel',
      (v) => BackendKindNotifySettingsDto.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});

BackendKindNotifySettingsDto _$BackendKindNotifySettingsDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'BackendKindNotifySettingsDto',
  json,
  ($checkedConvert) {
    final val = BackendKindNotifySettingsDto(
      preview: $checkedConvert('preview', (v) => v as bool),
      mutedUntil: $checkedConvert('muted_until', (v) => (v as num?)?.toInt()),
    );
    return val;
  },
  fieldKeyMap: const {'mutedUntil': 'muted_until'},
);

Map<String, dynamic> _$BackendChatSettingsDto$MarkedUnreadToJson(
  BackendChatSettingsDto$MarkedUnread instance,
) => <String, dynamic>{'marked_unread': instance.markedUnread};

Map<String, dynamic> _$BackendChatSettingsDto$MutedUntilToJson(
  BackendChatSettingsDto$MutedUntil instance,
) => <String, dynamic>{'muted_until': instance.mutedUntil};

Map<String, dynamic> _$BackendChatSettingsDto$FolderToJson(
  BackendChatSettingsDto$Folder instance,
) => <String, dynamic>{'folder': instance.folder};
