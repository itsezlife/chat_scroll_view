/// The user's settings on the wire, both ways.
///
/// **Seam:** the DTOs' `fromJson` over the settings RPCs' answer, and the
/// chat settings' `toJson` as `update_chat_settings` takes it.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_settings_dto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../support/backend_payloads.dart';

void main() {
  test('the notification settings, kind by kind', () {
    final dto = BackendNotifySettingsDto.fromJson(
      BackendPayloads.notifySettings(),
    );

    expect((dto.direct.mutedUntil, dto.direct.preview), (null, true));
    expect((dto.group.mutedUntil, dto.group.preview), (4102444800, true));
    expect((dto.channel.mutedUntil, dto.channel.preview), (null, false));
  });

  test('settings without a kind are malformed', () {
    expect(
      () => BackendNotifySettingsDto.fromJson(
        BackendPayloads.notifySettings()..remove('group'),
      ),
      throwsA(isA<CheckedFromJsonException>()),
    );
  });

  test("a chat's settings carry the key changed alone, an unmute its null", () {
    const rows = <(BackendChatSettingsDto, Map<String, Object?>)>[
      (
        BackendChatSettingsDto$MarkedUnread(markedUnread: true),
        {'marked_unread': true},
      ),
      (BackendChatSettingsDto$MutedUntil(mutedUntil: 9), {'muted_until': 9}),
      (
        BackendChatSettingsDto$MutedUntil(mutedUntil: null),
        {'muted_until': null},
      ),
      (BackendChatSettingsDto$Folder(folder: 1), {'folder': 1}),
    ];
    for (final (dto, json) in rows) {
      expect(dto.toJson(), json);
    }
  });
}
