import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  const codec = OutgoingPayloadCodec$Json();

  test('a payload round-trips through its bytes', () {
    final payload = OutgoingPayload(
      sender: 'Hixie',
      body: 'hello **there**',
      linkPreview: MessageLinkPreview(
        options: LinkPreviewOptions(url: Uri.parse('https://example.com')),
      ),
      invertMedia: true,
    );

    expect(codec.decode(codec.encode(payload)), payload);
    expect(payload.extras, {
      'invertMedia': true,
      'linkPreview': isA<Map<String, Object?>>(),
    });
  });

  test('a payload journaled on devices decodes, and is written the same', () {
    const journaled =
        r'{"v":1,"sender":"Hixie","body":"привет\n😀",'
        '"extras":{"invertMedia":true},"items":[{"key":"remote-local%3Aa",'
        '"kind":"photo","w":4,"h":3,"bytes":2048,"name":"фото.jpg",'
        '"spoiler":true,"preview":"AQID"}],"at":1796117400000000}';

    final payload = codec.decode(utf8.encode(journaled));

    expect(payload.body, 'привет\n😀');
    expect(payload.sentAt, DateTime.utc(2026, 12, 1, 9, 30));
    expect(payload.items.single.fileName, 'фото.jpg');
    expect(payload.items.single.preview, [1, 2, 3]);
    expect(utf8.decode(codec.encode(payload)), journaled);
  });

  test('bytes that are no JSON, or no UTF-8, throw a FormatException', () {
    expect(() => codec.decode(utf8.encode('nope')), throwsFormatException);
    expect(
      () => codec.decode(
        Uint8List.fromList([...utf8.encode('{"v":1,"sender":"'), 0xC3, 0x28]),
      ),
      throwsFormatException,
    );
  });

  test('the stamp the row shows round-trips in UTC; a payload written '
      'without one reads back without one', () {
    final payload = OutgoingPayload(
      sender: 'Hixie',
      body: 'hi',
      sentAt: DateTime.utc(2026, 12, 1, 23, 59, 59, 900),
    );
    final bytes = codec.encode(payload);
    expect(codec.decode(bytes), payload);
    expect(
      (jsonDecode(utf8.decode(bytes)) as Map<String, Object?>)['at'],
      DateTime.utc(2026, 12, 1, 23, 59, 59, 900).microsecondsSinceEpoch,
    );
    expect(payload.withBody('edited').sentAt, payload.sentAt);
    expect(payload.withItems(const []).sentAt, payload.sentAt);

    final old = utf8.encode(
      jsonEncode({'v': 1, 'sender': 'Hixie', 'body': 'hi'}),
    );
    expect(codec.decode(old).sentAt, isNull);
    expect(
      () => codec.decode(
        utf8.encode(
          jsonEncode({'v': 1, 'sender': 'Hixie', 'body': 'hi', 'at': 'x'}),
        ),
      ),
      throwsFormatException,
    );
  });

  test('a payload read from the wire holds its link preview fields typed, '
      'equal whatever order the wire wrote its keys in', () {
    final wire = {
      'linkPreview': {'url': 'https://example.com', 'media': 'large'},
      'invertMedia': true,
    };
    final reordered = {
      'invertMedia': true,
      'linkPreview': {'media': 'large', 'url': 'https://example.com'},
    };

    final a = OutgoingPayload.fromWire(sender: 's', body: 'b', extras: wire);
    final b = OutgoingPayload.fromWire(
      sender: 's',
      body: 'b',
      extras: reordered,
    );

    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a.invertMedia, isTrue);
    expect(a.linkPreview?.options.url, Uri.parse('https://example.com'));
  });

  test('a payload without extras writes none and reads back empty', () {
    const payload = OutgoingPayload(sender: 'Hixie', body: 'hi');

    final map =
        jsonDecode(utf8.decode(codec.encode(payload))) as Map<String, Object?>;

    expect(map.containsKey('extras'), isFalse);
    expect(codec.decode(codec.encode(payload)).extras, isEmpty);
  });

  test('bytes of another version, or missing a field, throw a FormatException '
      'naming it', () {
    Uint8List bytesOf(Map<String, Object?> map) =>
        Uint8List.fromList(utf8.encode(jsonEncode(map)));

    expect(
      () => codec.decode(bytesOf({'v': 9, 'sender': 'a', 'body': 'b'})),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('v'),
        ),
      ),
    );
    expect(
      () => codec.decode(bytesOf({'v': 1, 'body': 'b'})),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('sender'),
        ),
      ),
    );
    expect(
      () => codec.decode(bytesOf({'v': 1, 'sender': 'a', 'body': 3})),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('body'),
        ),
      ),
    );
    expect(
      () => codec.decode(Uint8List.fromList(utf8.encode('[1]'))),
      throwsFormatException,
    );
  });

  test("a media message's items round-trip, each fact optional", () {
    final payload = OutgoingPayload(
      sender: 'Hixie',
      body: 'two',
      items: [
        OutgoingMediaItem(
          mediaKey: const MediaKey.remote('local:a'),
          kind: MediaItemKind.video,
          width: 1280,
          height: 720,
          byteSize: 2048,
          duration: const Duration(seconds: 3),
          fileName: 'clip.mp4',
          source: OutgoingSource.key(
            MediaKey.local('00000000-0000-4000-8000-000000000001'),
          ),
          isMade: true,
        ),
        const OutgoingMediaItem(
          mediaKey: MediaKey.remote('local:b'),
          kind: MediaItemKind.file,
          source: OutgoingSource.file('/files/b.pdf'),
        ),
        const OutgoingMediaItem(
          mediaKey: MediaKey.remote('local:e'),
          kind: MediaItemKind.audio,
          fileName: 'a.flac',
          mimeType: 'audio/flac',
        ),
        // A photo sent as a file.
        const OutgoingMediaItem(
          mediaKey: MediaKey.remote('local:d'),
          kind: MediaItemKind.file,
          form: MediaForm.still,
        ),
        const OutgoingMediaItem(
          mediaKey: MediaKey.remote('local:c'),
          kind: MediaItemKind.photo,
          spoiler: true,
        ),
      ],
    );

    expect(codec.decode(codec.encode(payload)), payload);
  });

  test('that a job makes the item, and its spoiler, are written only when set, '
      'and read as no from before they were written', () {
    const codec = OutgoingMediaItemCodec();
    const item = OutgoingMediaItem(
      mediaKey: MediaKey.remote('local:a'),
      kind: MediaItemKind.video,
    );
    final stored = codec.encode(item);
    expect(stored, isNot(contains('made')));
    expect(stored, isNot(contains('spoiler')));
    expect(codec.decode(stored).isMade, isFalse);
    expect(codec.decode(stored).spoiler, isFalse);
    expect(
      () => codec.decode({...stored, 'spoiler': 1}),
      throwsFormatException,
    );
    expect(
      () => codec.decode({...stored, 'made': 1}),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('"made"'),
        ),
      ),
    );
  });

  group('a sound says what its row draws without the file:', () {
    const codec = OutgoingMediaItemCodec();
    final waveform = Waveform.fromPeaks([
      for (var bar = 0; bar < 100; bar++) bar % 32,
    ]);
    for (final (name, item) in [
      (
        'a voice its waveform, and that it plays once',
        OutgoingMediaItem(
          mediaKey: const MediaKey.remote('local:v'),
          kind: MediaItemKind.voice,
          duration: const Duration(seconds: 4),
          byteSize: 9000,
          mimeType: 'audio/ogg',
          audio: AudioDetails.voice(waveform),
          lifetime: MediaLifetime.once,
        ),
      ),
      (
        'a track its title, its performer and its cover',
        const OutgoingMediaItem(
          mediaKey: MediaKey.remote('local:t'),
          kind: MediaItemKind.audio,
          audio: AudioDetails.track(
            title: 'Song',
            performer: 'Band',
            cover: ContentKey.document('cover'),
          ),
        ),
      ),
      (
        'a round video that it goes some seconds after it was seen',
        const OutgoingMediaItem(
          mediaKey: MediaKey.remote('local:r'),
          kind: MediaItemKind.round,
          mimeType: 'video/mp4',
          lifetime: MediaLifetime.seconds(5),
        ),
      ),
    ]) {
      test(name, () {
        final kept =
            jsonDecode(jsonEncode(codec.encode(item))) as Map<String, Object?>;
        final read = codec.decode(kept);

        expect(read, item);
        final shown = read.toMediaItem(
          id: const MediaItemId('1'),
          localKey: const ContentKey.document('local:a'),
        );
        expect((shown.audio, shown.lifetime), (item.audio, item.lifetime));
        expect(
          shown.audio != null || shown.lifetime != MediaLifetime.none,
          isTrue,
        );
        expect(
          read.withPreview(null).withSpoiler(spoiler: false),
          item,
          reason: 'a copy keeps them',
        );
      });
    }

    test('one that says neither is written as before', () {
      const item = OutgoingMediaItem(
        mediaKey: MediaKey.remote('local:v'),
        kind: MediaItemKind.voice,
      );
      expect(codec.encode(item).keys, ['key', 'kind']);
    });

    for (final (field, value) in [
      ('waveform', '%'),
      ('waveform', 1),
      ('title', 1),
      ('lifetime', 0),
      ('lifetime', 'twice'),
      ('cover', 'nowhere'),
    ]) {
      test('$field: $value is not read, and is named', () {
        expect(
          () => codec.decode({
            'key': const MediaKey.remote('local:v').encoded,
            'kind': field == 'waveform' ? 'voice' : 'audio',
            field: value,
          }),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains('"$field"'),
            ),
          ),
        );
      });
    }
  });

  test("an item's small preview round-trips and is its descriptor's "
      'raster preview', () {
    final preview = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
    final item = OutgoingMediaItem(
      mediaKey: const MediaKey.remote('local:a'),
      kind: MediaItemKind.photo,
      source: const OutgoingSource.file('/a.jpg'),
      preview: preview,
    );
    const itemCodec = OutgoingMediaItemCodec();

    final stored = itemCodec.encode(item);
    final restored = itemCodec.decode(stored);

    expect(stored['preview'], base64Encode(preview));
    expect(restored, item);
    expect(restored.preview, preview);
    expect(
      restored
          .toMediaItem(
            id: const MediaItemId('1'),
            localKey: const ContentKey.document('local:a'),
          )
          .descriptor
          .preview,
      ContentPreview.raster(preview),
    );
    expect(restored.mediaDescriptor?.preview, MediaPreview.raster(preview));
  });

  test('an item kept before previews were reads as none; a preview that is '
      'no base64 throws naming it', () {
    const itemCodec = OutgoingMediaItemCodec();

    expect(
      itemCodec.decode({
        'key': const MediaKey.remote('local:a').encoded,
        'kind': 'photo',
      }).preview,
      isNull,
    );
    expect(
      () => itemCodec.decode({
        'key': const MediaKey.remote('local:a').encoded,
        'kind': 'photo',
        'preview': '%%%',
      }),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('"preview"'),
        ),
      ),
    );
    expect(
      () => itemCodec.decode({
        'key': const MediaKey.remote('local:a').encoded,
        'kind': 'photo',
        'preview': 3,
      }),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('"preview"'),
        ),
      ),
    );
  });

  test('withPreview keeps every other fact', () {
    const item = OutgoingMediaItem(
      mediaKey: MediaKey.remote('local:a'),
      kind: MediaItemKind.video,
      width: 2,
      height: 3,
      byteSize: 4,
      duration: Duration(seconds: 5),
      fileName: 'a.mp4',
      mimeType: 'video/mp4',
      source: OutgoingSource.file('/a.mp4'),
      form: MediaForm.video,
    );
    final preview = Uint8List.fromList([1, 2]);

    final withPreview = item.withPreview(preview);

    expect(withPreview.preview, preview);
    expect(withPreview.withPreview(null), item);
  });

  test('a payload journaled before items were kept reads as none', () {
    final bytes = Uint8List.fromList(
      utf8.encode(jsonEncode({'v': 1, 'sender': 'a', 'body': 'b'})),
    );

    expect(codec.decode(bytes).items, isEmpty);
  });

  test('an item of the wrong shape throws a FormatException naming it', () {
    Uint8List bytesOf(Object? items) => Uint8List.fromList(
      utf8.encode(
        jsonEncode({'v': 1, 'sender': 'a', 'body': 'b', 'items': items}),
      ),
    );

    expect(
      () => codec.decode(bytesOf('x')),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('items'),
        ),
      ),
    );
    expect(
      () => codec.decode(
        bytesOf([
          {'kind': 'photo'},
        ]),
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('key'),
        ),
      ),
    );
    expect(
      () => codec.decode(
        bytesOf([
          {'key': 'nope', 'kind': 'photo'},
        ]),
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('"key"'),
        ),
      ),
    );
    expect(
      () => codec.decode(
        bytesOf([
          {
            'key': const MediaKey.remote('x').encoded,
            'kind': 'photo',
            'w': 'wide',
          },
        ]),
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('"w"'),
        ),
      ),
    );
    expect(
      () => codec.decode(
        bytesOf([
          {
            'key': const MediaKey.remote('x').encoded,
            'kind': 'file',
            'form': 'hologram',
          },
        ]),
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('"form"'),
        ),
      ),
    );
  });
}
