/// An Edge Function's `error` object, decoded.
///
/// **Seam:** `BackendErrorDto.fromJson`.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_error_dto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/backend_payloads.dart';

void main() {
  test('an error', () {
    final dto = BackendErrorDto.fromJson(
      BackendPayloads.error('rate_limited', retryAfterMs: 4000),
    );

    expect(
      (dto.slug, dto.message, dto.retryAfterMs),
      ('rate_limited', 'words', 4000),
    );
  });
}
