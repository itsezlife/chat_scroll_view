// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backend_message_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BackendLoadedChatDto _$BackendLoadedChatDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendLoadedChatDto', json, ($checkedConvert) {
  final val = BackendLoadedChatDto(
    chat: $checkedConvert(
      'chat',
      (v) => BackendChatEntryDto.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});

BackendChatEntryDto _$BackendChatEntryDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendChatEntryDto', json, ($checkedConvert) {
      final val = BackendChatEntryDto(
        lastMessage: $checkedConvert(
          'last_message',
          (v) => v == null
              ? null
              : BackendLastMessageDto.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    }, fieldKeyMap: const {'lastMessage': 'last_message'});

BackendLastMessageDto _$BackendLastMessageDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendLastMessageDto', json, ($checkedConvert) {
  final val = BackendLastMessageDto(
    id: $checkedConvert('id', (v) => (v as num).toInt()),
  );
  return val;
});

BackendMessagesDto _$BackendMessagesDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'BackendMessagesDto',
      json,
      ($checkedConvert) {
        final val = BackendMessagesDto(
          messages: $checkedConvert(
            'messages',
            (v) => (v as List<dynamic>)
                .map(
                  (e) => BackendMessageDto.fromJson(e as Map<String, dynamic>),
                )
                .toList(),
          ),
          hasOlder: $checkedConvert('has_older', (v) => v as bool),
          hasNewer: $checkedConvert('has_newer', (v) => v as bool),
          oldestId: $checkedConvert('oldest_id', (v) => (v as num?)?.toInt()),
          newestId: $checkedConvert('newest_id', (v) => (v as num?)?.toInt()),
        );
        return val;
      },
      fieldKeyMap: const {
        'hasOlder': 'has_older',
        'hasNewer': 'has_newer',
        'oldestId': 'oldest_id',
        'newestId': 'newest_id',
      },
    );

BackendChangesDto _$BackendChangesDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendChangesDto', json, ($checkedConvert) {
      final val = BackendChangesDto(
        changes: $checkedConvert(
          'changes',
          (v) => (v as List<dynamic>)
              .map((e) => BackendChangeDto.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
        cursor: $checkedConvert('cursor', (v) => v as String),
        tooFar: $checkedConvert('too_far', (v) => v as bool),
      );
      return val;
    }, fieldKeyMap: const {'tooFar': 'too_far'});

BackendChangeDto _$BackendChangeDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendChangeDto', json, ($checkedConvert) {
      final val = BackendChangeDto(
        id: $checkedConvert('id', (v) => (v as num).toInt()),
        deleted: $checkedConvert('deleted', (v) => v as bool),
        message: $checkedConvert(
          'message',
          (v) => v == null
              ? null
              : BackendMessageDto.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

BackendStoredMessageDto _$BackendStoredMessageDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendStoredMessageDto', json, ($checkedConvert) {
  final val = BackendStoredMessageDto(
    message: $checkedConvert(
      'message',
      (v) => BackendMessageDto.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});

BackendReadStateDto _$BackendReadStateDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'BackendReadStateDto',
      json,
      ($checkedConvert) {
        final val = BackendReadStateDto(
          lastReadMessageId: $checkedConvert(
            'last_read_message_id',
            (v) => (v as num?)?.toInt(),
          ),
        );
        return val;
      },
      fieldKeyMap: const {'lastReadMessageId': 'last_read_message_id'},
    );
