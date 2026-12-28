// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backend_presence_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BackendStatusDto _$BackendStatusDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'BackendStatusDto',
      json,
      ($checkedConvert) {
        final val = BackendStatusDto(
          userId: $checkedConvert('user_id', (v) => (v as num).toInt()),
          kind: $checkedConvert(
            'kind',
            (v) => $enumDecode(
              _$BackendStatusKindEnumMap,
              v,
              unknownValue: BackendStatusKind.unknown,
            ),
          ),
          until: $checkedConvert('until', (v) => (v as num?)?.toInt()),
          lastSeen: $checkedConvert('last_seen', (v) => (v as num?)?.toInt()),
        );
        return val;
      },
      fieldKeyMap: const {'userId': 'user_id', 'lastSeen': 'last_seen'},
    );

const _$BackendStatusKindEnumMap = {
  BackendStatusKind.online: 'online',
  BackendStatusKind.offline: 'offline',
  BackendStatusKind.recently: 'recently',
  BackendStatusKind.withinWeek: 'within_week',
  BackendStatusKind.withinMonth: 'within_month',
  BackendStatusKind.longAgo: 'long_ago',
  BackendStatusKind.unknown: 'unknown',
};

BackendChatActionDto _$BackendChatActionDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'BackendChatActionDto',
  json,
  ($checkedConvert) {
    final val = BackendChatActionDto(
      chatId: $checkedConvert('chat_id', (v) => (v as num).toInt()),
      userId: $checkedConvert('user_id', (v) => (v as num).toInt()),
      name: $checkedConvert('name', (v) => v as String),
      kind: $checkedConvert('kind', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {'chatId': 'chat_id', 'userId': 'user_id'},
);

BackendServerTimeDto _$BackendServerTimeDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendServerTimeDto', json, ($checkedConvert) {
  final val = BackendServerTimeDto(
    serverTime: $checkedConvert('server_time', (v) => (v as num).toInt()),
  );
  return val;
}, fieldKeyMap: const {'serverTime': 'server_time'});

BackendChatOnlineDto _$BackendChatOnlineDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendChatOnlineDto', json, ($checkedConvert) {
  final val = BackendChatOnlineDto(
    members: $checkedConvert('members', (v) => (v as num).toInt()),
    online: $checkedConvert('online', (v) => (v as num).toInt()),
  );
  return val;
});
