import 'dart:convert';

import 'package:account_cache_drift/src/chat_summary_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const topCodec = ChatTopMessageCodec();
  const draftCodec = ChatDraftCodec();

  final top = ChatTopMessage(
    id: 9,
    sender: 'sender "x"',
    date: DateTime.fromMicrosecondsSinceEpoch(1234567, isUtc: true),
    preview: 'line\nbreak \u{1F44D}',
    outgoing: true,
  );
  final draft = ChatDraft(
    text: RichText('bold draft', const [Entity(0, 4, EntityKind.bold)]),
    date: DateTime.fromMicrosecondsSinceEpoch(7654321, isUtc: true),
  );

  group('the top message', () {
    test('round-trips', () {
      expect(topCodec.decode(topCodec.encode(top)), top);
    });

    test('is written in version 1', () {
      expect(jsonDecode(topCodec.encode(top)), {
        'v': 1,
        'id': 9,
        'sender': 'sender "x"',
        'date': 1234567,
        'preview': 'line\nbreak \u{1F44D}',
        'outgoing': true,
      });
    });

    test('decodes a local date as the same instant, in UTC', () {
      final local = ChatTopMessage(
        id: 1,
        sender: 's',
        date: DateTime.fromMicrosecondsSinceEpoch(5),
        preview: 'p',
        outgoing: false,
      );

      final read = topCodec.decode(topCodec.encode(local));

      expect(read, local);
      expect(read.date.isUtc, isTrue);
    });

    for (final (name, input) in [
      ('not JSON', 'nope'),
      ('not an object', '[1]'),
      ('without a version', '{"id": 1}'),
      ('of an unknown version', '{"v": 2}'),
      (
        'with a missing field',
        '{"v": 1, "id": 1, "sender": "s", "date": 1, "outgoing": true}',
      ),
      (
        'with a mistyped field',
        '{"v": 1, "id": "1", "sender": "s", "date": 1, "preview": "p", '
            '"outgoing": true}',
      ),
    ]) {
      test('refuses one $name', () {
        expect(() => topCodec.decode(input), throwsFormatException);
      });
    }
  });

  group('the draft', () {
    test('round-trips with its rich text', () {
      expect(draftCodec.decode(draftCodec.encode(draft)), draft);
    });

    test('is written in version 1 over the rich-text wire', () {
      expect(jsonDecode(draftCodec.encode(draft)), {
        'v': 1,
        'text': draft.text.toJson(),
        'date': 7654321,
      });
    });

    for (final (name, input) in [
      ('of an unknown version', '{"v": 3, "text": {"text": ""}, "date": 1}'),
      ('without a date', '{"v": 1, "text": {"text": ""}}'),
      ('whose text is not rich text', '{"v": 1, "text": 7, "date": 1}'),
    ]) {
      test('refuses one $name', () {
        expect(() => draftCodec.decode(input), throwsFormatException);
      });
    }
  });
}
