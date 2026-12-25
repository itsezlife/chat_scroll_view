// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backend_error_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BackendErrorDto _$BackendErrorDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendErrorDto', json, ($checkedConvert) {
      final val = BackendErrorDto(
        slug: $checkedConvert('slug', (v) => v as String?),
        message: $checkedConvert('message', (v) => v as String?),
        retryAfterMs: $checkedConvert(
          'retry_after_ms',
          (v) => (v as num?)?.toInt(),
        ),
      );
      return val;
    }, fieldKeyMap: const {'retryAfterMs': 'retry_after_ms'});
