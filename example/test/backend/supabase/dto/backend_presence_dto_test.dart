/// The presence answers and events, decoded.
///
/// **Seam:** each DTO's `fromJson` over what the SQL functions send.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_presence_dto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

void main() {
  test('a status by its kind; a later kind is unknown', () {
    final rows = <(Map<String, dynamic>, BackendStatusKind, int?, int?)>[
      ({'kind': 'online', 'until': 7}, BackendStatusKind.online, 7, null),
      ({'kind': 'offline', 'last_seen': 8}, BackendStatusKind.offline, null, 8),
      ({'kind': 'recently'}, BackendStatusKind.recently, null, null),
      ({'kind': 'within_week'}, BackendStatusKind.withinWeek, null, null),
      ({'kind': 'within_month'}, BackendStatusKind.withinMonth, null, null),
      ({'kind': 'long_ago'}, BackendStatusKind.longAgo, null, null),
      ({'kind': 'asleep'}, BackendStatusKind.unknown, null, null),
    ];
    for (final (json, kind, until, lastSeen) in rows) {
      final dto = BackendStatusDto.fromJson({'user_id': 3, ...json});
      expect(
        (dto.userId, dto.kind, dto.until, dto.lastSeen),
        (3, kind, until, lastSeen),
        reason: '$json',
      );
    }
  });

  test('a status without its user is malformed', () {
    expect(
      () => BackendStatusDto.fromJson(const {'kind': 'recently'}),
      throwsA(isA<CheckedFromJsonException>()),
    );
  });

  test('a send action, and its cancel', () {
    String? kind(String? sent) {
      final dto = BackendChatActionDto.fromJson({
        'chat_id': 42,
        'user_id': 3,
        'name': 'Anna',
        'kind': sent,
      });
      expect((dto.chatId, dto.userId, dto.name), (42, 3, 'Anna'));
      return dto.kind;
    }

    expect(kind('typing'), 'typing');
    expect(kind(null), isNull);
  });

  test("the server's time", () {
    expect(
      BackendServerTimeDto.fromJson(const {
        'server_time': 1786449600123,
      }).serverTime,
      1786449600123,
    );
  });

  test('a chat online', () {
    final dto = BackendChatOnlineDto.fromJson(const {
      'members': 12,
      'online': 3,
    });
    expect((dto.members, dto.online), (12, 3));
  });
}
