import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_outbox/chat_outbox.dart';
import 'package:flutter_test/flutter_test.dart';

/// The pending action's journal record: a round trip, the stored form, and
/// a [FormatException] naming the field for every bad input. And the edit
/// target's key form.
void main() {
  const codec = PendingActionRecordCodec();

  // Every byte value, so a text round trip would show.
  final bytes = Uint8List.fromList(List.generate(256, (i) => i));

  final record = PendingActionRecord(
    kind: PendingActionKind.edit,
    chatId: const ChatId('c:1'),
    target: 's:42',
    id: 'e1',
    payload: bytes,
    base: Uint8List.fromList([1, 2]),
  );

  Uint8List encodeJson(Map<String, Object?> json) =>
      utf8.encode(jsonEncode(json));

  Map<String, Object?> stored() =>
      jsonDecode(utf8.decode(codec.encode(record))) as Map<String, Object?>;

  test('round-trips, with and without a base', () {
    expect(codec.decode(codec.encode(record)), record);
    final baseless = PendingActionRecord(
      kind: PendingActionKind.edit,
      chatId: const ChatId('c1'),
      target: 'c:abc',
      id: 'e2',
      payload: Uint8List(0),
    );
    expect(codec.decode(codec.encode(baseless)), baseless);
    expect(codec.decode(codec.encode(baseless)).base, isNull);
  });

  test('the stored form is version 1 JSON with base64 bytes', () {
    expect(stored(), {
      'v': 1,
      'kind': 'edit',
      'chat': 'c:1',
      'target': 's:42',
      'id': 'e1',
      'payload': base64.encode(bytes),
      'base': base64.encode([1, 2]),
    });
  });

  test('an edit that builds on another is version 5 and names it', () {
    final dependent = PendingActionRecord(
      kind: PendingActionKind.edit,
      chatId: const ChatId('c1'),
      target: 's:42',
      id: 'e2',
      payload: Uint8List(0),
      base: Uint8List(0),
      after: 'e1',
    );
    final bytes = codec.encode(dependent);
    expect(codec.decode(bytes), dependent);
    expect(codec.decode(bytes).after, 'e1');
    final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    expect(json['v'], 5);
    expect(json['after'], 'e1');
    expect(
      () => codec.decode(encodeJson(json..['after'] = 7)),
      throwsFormatException,
    );
  });

  final bad = <String, Map<String, Object?> Function()>{
    'v': () => stored()..['v'] = 7,
    'kind': () => stored()..['kind'] = 'react',
    'chat': () => stored()..remove('chat'),
    'target': () => stored()..['target'] = 7,
    'id': () => stored()..['id'] = 'a:b',
    'payload': () => stored()..['payload'] = '%%%',
    'base': () => stored()..['base'] = null,
    'after': () => stored()..['after'] = 'e0',
  };
  for (final MapEntry(key: field, value: json) in bad.entries) {
    test('a bad "$field" throws a FormatException naming it', () {
      expect(
        () => codec.decode(encodeJson(json())),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            anyOf(contains('"$field"'), contains('version')),
          ),
        ),
      );
    });
  }

  test('an action of a later kind is stored at its version and read back', () {
    for (final kind in PendingActionKind.values) {
      final action = PendingActionRecord(
        kind: kind,
        chatId: const ChatId('c1'),
        target: 'chat',
        id: 'a1',
        payload: Uint8List.fromList([7]),
      );
      final json =
          jsonDecode(utf8.decode(codec.encode(action))) as Map<String, Object?>;
      expect(json['v'], switch (kind) {
        PendingActionKind.edit => 1,
        PendingActionKind.markUnread || PendingActionKind.deleteChat => 3,
        PendingActionKind.pinnedOrder => 4,
        PendingActionKind.readReactions ||
        PendingActionKind.readAllReactions => 6,
        _ => 2,
      });
      expect(json['kind'], kind.name);
      expect(codec.decode(codec.encode(action)), action);
    }
  });

  test('version 2 does not hold the kinds version 3 added', () {
    for (final kind in ['markUnread', 'deleteChat']) {
      expect(
        () => codec.decode(
          encodeJson(
            stored()
              ..['v'] = 2
              ..['kind'] = kind
              ..['target'] = 'chat',
          ),
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('"kind"'),
          ),
        ),
        reason: kind,
      );
    }
  });

  test('version 3 does not hold the kind version 4 added', () {
    expect(
      () => codec.decode(
        encodeJson(
          stored()
            ..['v'] = 3
            ..['kind'] = 'pinnedOrder'
            ..['target'] = 'chat',
        ),
      ),
      throwsFormatException,
    );
  });

  test('version 5 does not hold the kinds version 6 added', () {
    for (final kind in ['readReactions', 'readAllReactions']) {
      expect(
        () => codec.decode(
          encodeJson(
            stored()
              ..['v'] = 5
              ..['kind'] = kind
              ..['target'] = 'chat',
          ),
        ),
        throwsFormatException,
        reason: kind,
      );
    }
  });

  test('version 1 holds edits alone', () {
    expect(
      () => codec.decode(encodeJson(stored()..['kind'] = 'delete')),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('"kind"'),
        ),
      ),
    );
  });

  test('bytes that are no JSON object throw a FormatException', () {
    expect(
      () => codec.decode(Uint8List.fromList([0xff])),
      throwsFormatException,
    );
    expect(() => codec.decode(encodeJson({})), throwsFormatException);
    expect(() => codec.decode(utf8.encode('[]')), throwsFormatException);
  });

  test('the record never prints its bytes', () {
    expect('$record', isNot(contains(bytes.join(','))));
  });

  group('EditTarget', () {
    test('keys round-trip', () {
      for (final target in [
        const EditTarget.sent(42),
        const EditTarget.outgoing(ClientMessageId('abc')),
      ]) {
        expect(EditTarget.parse(target.key), target);
      }
      expect(const EditTarget.sent(42).key, 's:42');
      expect(const EditTarget.outgoing(ClientMessageId('abc')).key, 'c:abc');
    });

    test('any other text throws a FormatException', () {
      for (final key in ['', 's:', 's:x', 'c:', 'x:1', 's:1:2']) {
        expect(() => EditTarget.parse(key), throwsFormatException, reason: key);
      }
    });
  });
}
