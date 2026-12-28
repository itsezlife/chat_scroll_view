/// The message functions' answers, decoded.
///
/// **Seam:** each DTO's `fromJson` over the function's whole answer.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_message_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_sync_dto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../support/backend_payloads.dart';

final _malformed = throwsA(isA<CheckedFromJsonException>());

void main() {
  test('a message', () {
    final dto = BackendMessageDto.fromJson(
      BackendPayloads.message(
        7,
        extra: {'legacy_sender': 'alice'},
        clientMessageId: 'cm1',
      ),
    );

    expect((dto.id, dto.senderId, dto.flags), (7, 2, 0));
    expect((dto.createdAt, dto.updatedAt), (1583108356, 1583108416));
    expect(dto.content, 'hello');
    expect(dto.extra?.legacySender, 'alice');
    expect(dto.clientMessageId, 'cm1');
  });

  test('a message without its sender, or with a time that is not a number, '
      'is malformed: nothing is made up for it', () {
    for (final (key, value) in const [
      ('sender_id', null),
      ('created_at', '2020-03-02T00:19:16Z'),
      ('updated_at', null),
      ('content', null),
    ]) {
      expect(
        () => BackendMessageDto.fromJson({
          ...BackendPayloads.message(7),
          key: value,
        }),
        _malformed,
        reason: key,
      );
    }
  });

  test('a loaded chat, and one without a message', () {
    int? newest(int? id) => BackendLoadedChatDto.fromJson(
      BackendPayloads.loadedChat(newest: id),
    ).chat.lastMessage?.id;

    expect(newest(10004), 10004);
    expect(newest(null), isNull);
    expect(() => BackendLoadedChatDto.fromJson(const {}), _malformed);
  });

  test('a range of messages', () {
    final dto = BackendMessagesDto.fromJson(
      BackendPayloads.messages([
        BackendPayloads.message(64),
        BackendPayloads.message(65),
      ]),
    );

    expect([for (final message in dto.messages) message.id], [64, 65]);
    expect((dto.hasOlder, dto.hasNewer), (true, false));
    expect((dto.oldestId, dto.newestId), (1, 70));
  });

  test('the changes', () {
    final dto = BackendChangesDto.fromJson(BackendPayloads.changes());

    expect(
      [for (final c in dto.changes) (c.id, c.deleted, c.message?.content)],
      [(3, true, null), (4, false, 'edited'), (5, false, '')],
    );
    expect((dto.cursor, dto.tooFar), ('1583108356000000:5', false));
  });

  test('a stored message', () {
    final dto = BackendStoredMessageDto.fromJson({
      'message': BackendPayloads.message(9),
    });

    expect(dto.message.id, 9);
  });

  test('a read state, and none yet', () {
    int? mark(int? id) => BackendReadStateDto.fromJson(
      BackendPayloads.readState(id),
    ).lastReadMessageId;

    expect(mark(9951), 9951);
    expect(mark(null), isNull);
  });
}
