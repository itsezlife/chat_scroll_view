/// The account sync answers no update carries, decoded. A log row by kind,
/// a dialog and a difference are read in `backend_adapter_test.dart`, from
/// the same JSON as their mapping.
///
/// **Seam:** each DTO's `fromJson` over the function's whole answer.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_sync_dto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/backend_payloads.dart';

void main() {
  const state = {'pts': 9, 'date': 1583108356};

  test('a join, with the state it starts from', () {
    final dto = BackendJoinDto.fromJson(const {'user_id': 7, 'state': state});

    expect((dto.userId, dto.state.pts, dto.state.date), (7, 9, 1583108356));
  });

  test('a page of dialogs, the last one without a token', () {
    String? token(String? next) => BackendDialogsDto.fromJson({
      'dialogs': const <Object?>[],
      'next_page_token': next,
      'state': state,
    }).nextPageToken;

    expect(token('50'), '50');
    expect(token(null), isNull);
  });

  test('dialogs by id', () {
    final dto = BackendPeerDialogsDto.fromJson(const {
      'dialogs': <Object?>[],
      'state': state,
    });

    expect(dto.dialogs, isEmpty);
    expect(dto.state.pts, 9);
  });

  test('a chat filter comes back as it was sent', () {
    final dto = BackendChatFilterDto.fromJson(BackendPayloads.filter());

    expect(dto.includeKinds, [
      BackendChatFilterKind.nonContacts,
      BackendChatFilterKind.groups,
    ]);
    expect(dto.toJson(), BackendPayloads.filter());
  });
}
