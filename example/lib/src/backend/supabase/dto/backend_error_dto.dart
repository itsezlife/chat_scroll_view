import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'backend_error_dto.g.dart';

/// The `error` object an Edge Function answers a refusal with: `{ code,
/// slug, message, retry_after_ms, extra }`.
@immutable
@JsonSerializable(
  fieldRename: FieldRename.snake,
  createToJson: false,
  checked: true,
)
final class BackendErrorDto {
  /// See the fields.
  const BackendErrorDto({this.slug, this.message, this.retryAfterMs});

  /// Decodes an `error` object.
  factory BackendErrorDto.fromJson(Map<String, dynamic> json) =>
      _$BackendErrorDtoFromJson(json);

  /// What went wrong, by name.
  final String? slug;

  /// The server's words, for the log.
  final String? message;

  /// The wait asked for, in milliseconds; 0 for none.
  final int? retryAfterMs;
}
