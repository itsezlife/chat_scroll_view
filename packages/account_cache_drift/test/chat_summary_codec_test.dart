import 'dart:convert';
import 'dart:typed_data';

import 'package:account_cache_drift/src/chat_summary_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const topCodec = ChatTopMessageCodec();
  const draftCodec = ChatDraftCodec();
  // A photo as its message describes it: form, size, the small preview.
  final photo = ContentDescriptor(
    key: const ContentKey.document('p:1'),
    mediaForm: MediaForm.still,
    size: const ContentSize(1280, 853),
    preview: ContentPreview.raster(Uint8List.fromList(const [255, 216, 1])),
  );

  final top = ChatTopMessage(
    id: 9,
    sender: 'sender "x"',
    date: DateTime.fromMicrosecondsSinceEpoch(1234567, isUtc: true),
    preview: MessagePreview(
      kind: MessagePreviewKind.photo,
      count: 2,
      text: RichText('caption', const [Entity(0, 3, EntityKind.spoiler)]),
      thumbs: [
        MessagePreviewThumb.of(photo, spoiler: true),
        const MessagePreviewThumb(ContentKey.document('v:1'), plays: true),
      ],
      fileName: 'a.pdf',
      emoji: '\u{1F44D}',
    ),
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

    test('round-trips one whose content is gone', () {
      final spent = ChatTopMessage(
        id: top.id,
        sender: top.sender,
        date: top.date,
        preview: const MessagePreview(
          kind: MessagePreviewKind.photo,
          count: 2,
          viewOnce: true,
        ).toSpent(),
        outgoing: top.outgoing,
      );
      expect(spent.preview.spent, isTrue);
      expect(topCodec.decode(topCodec.encode(spent)), spent);
    });

    test('round-trips one that stays some seconds, and one counted down', () {
      const timed = MessagePreview(
        kind: MessagePreviewKind.video,
        viewOnce: true,
        staysFor: Duration(seconds: 30),
      );
      for (final preview in [
        timed,
        timed.toOpened(at: DateTime.utc(2026, 1, 1, 12, 0, 0, 0, 7)),
      ]) {
        final written = ChatTopMessage(
          id: top.id,
          sender: top.sender,
          date: top.date,
          preview: preview,
          outgoing: top.outgoing,
        );
        final read = topCodec.decode(topCodec.encode(written));
        expect(read.preview.staysFor, const Duration(seconds: 30));
        expect(read.preview.goesAt, preview.goesAt);
        expect(read, written);
      }
    });

    test('is written in version 3, a thumb with its descriptor', () {
      expect(jsonDecode(topCodec.encode(top)), {
        'v': 3,
        'id': 9,
        'sender': 'sender "x"',
        'date': 1234567,
        'preview': {
          'kind': 'photo',
          'count': 2,
          'text': top.preview.text.toJson(),
          'thumbs': [
            {
              'key': 'document:p:1',
              'plays': false,
              'spoiler': true,
              'descriptor': const ContentDescriptorCodec().encode(photo),
            },
            {'key': 'document:v:1', 'plays': true, 'spoiler': false},
          ],
          'file': 'a.pdf',
          'emoji': '\u{1F44D}',
        },
        'outgoing': true,
      });
    });

    test('reads what goes once opened without the picture an earlier build '
        'kept of it', () {
      final read = topCodec.decode(
        '{"v": 3, "id": 1, "sender": "s", "date": 1, "outgoing": true, '
        '"preview": {"kind": "round_video", "count": 1, "text": {"text": ""}, '
        '"thumbs": [{"key": "document:r:1", "plays": true, "spoiler": false}], '
        '"viewOnce": true}}',
      );
      expect(read.preview.kind, MessagePreviewKind.roundVideo);
      expect(read.preview.viewOnce, isTrue);
      expect(read.preview.thumbs, isEmpty);
    });

    test('reads version 1, its preview a plain line', () {
      final read = topCodec.decode(
        '{"v": 1, "id": 1, "sender": "s", "date": 1, "preview": "p", '
        '"outgoing": false}',
      );
      expect(read.preview, MessagePreview.text('p'));
    });

    test('reads version 2, its thumbs by their keys alone', () {
      final read = topCodec.decode(
        '{"v": 2, "id": 1, "sender": "s", "date": 1, "outgoing": false, '
        '"preview": {"kind": "photo", "count": 1, "text": {"text": ""}, '
        '"thumbs": [{"key": "document:p:1", "plays": false, '
        '"spoiler": true}]}}',
      );
      expect(read.preview.thumbs, const [
        MessagePreviewThumb(ContentKey.document('p:1'), spoiler: true),
      ]);
    });

    test('keeps a thumb whose descriptor does not read, or names another '
        'key, by its key alone', () {
      final read = topCodec.decode(
        '{"v": 3, "id": 1, "sender": "s", "date": 1, "outgoing": false, '
        '"preview": {"kind": "photo", "count": 2, "text": {"text": ""}, '
        '"thumbs": [{"key": "document:p:1", "plays": false, "spoiler": false, '
        '"descriptor": {"key": "document:p:1", "size": [0, 0]}}, '
        '{"key": "document:p:2", "plays": false, "spoiler": false, '
        '"descriptor": {"key": "document:other"}}]}}',
      );
      expect(read.preview.thumbs, const [
        MessagePreviewThumb(ContentKey.document('p:1')),
        MessagePreviewThumb(ContentKey.document('p:2')),
      ]);
    });

    test('reads an unknown kind as words and drops a thumb it cannot key', () {
      final read = topCodec.decode(
        '{"v": 2, "id": 1, "sender": "s", "date": 1, "outgoing": false, '
        '"preview": {"kind": "hologram", "count": 1, "text": {"text": "x"}, '
        '"thumbs": [{"key": "??", "plays": false, "spoiler": false}]}}',
      );
      expect(read.preview, const MessagePreview(text: RichText.plain('x')));
    });

    test('decodes a local date as the same instant, in UTC', () {
      final local = ChatTopMessage(
        id: 1,
        sender: 's',
        date: DateTime.fromMicrosecondsSinceEpoch(5),
        preview: MessagePreview.text('p'),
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
      ('of an unknown version', '{"v": 4}'),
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
