import 'dart:convert';
import 'dart:typed_data';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const codec = MediaItemCodec();

  MediaItem roundTrip(MediaItem item) => codec.decode(
    jsonDecode(jsonEncode(codec.encode(item))) as Map<String, Object?>,
  );

  test('round-trips a photo with every fact the cells draw from', () {
    final item = MediaItem(
      id: const MediaItemId('a1'),
      kind: MediaItemKind.photo,
      spoiler: true,
      descriptor: ContentDescriptor(
        key: const ContentKey.document('photo-1'),
        mediaForm: MediaForm.still,
        size: const ContentSize(1280, 960),
        byteSize: 182044,
        thumbnail: const ThumbnailRef('thumb:photo-1'),
        preview: ContentPreview.raster(Uint8List.fromList([255, 216, 0, 1])),
        fileName: 'beach.jpg',
        mimeType: 'image/jpeg',
      ),
    );

    expect(roundTrip(item), item);
  });

  test('round-trips a video, a GIF and a file', () {
    final items = [
      MediaItem(
        id: const MediaItemId('v'),
        kind: MediaItemKind.video,
        descriptor: const ContentDescriptor(
          key: ContentKey.external('https://host/clip.mp4'),
          mediaForm: MediaForm.video,
          animated: true,
          streamable: true,
          size: ContentSize(1920, 1080),
          duration: Duration(minutes: 1, seconds: 3, milliseconds: 250),
          byteSize: 4 << 20,
        ),
      ),
      MediaItem(
        id: const MediaItemId('g'),
        descriptor: const ContentDescriptor(
          key: ContentKey.document('gif'),
          semanticKind: SemanticKind.gif,
          mediaForm: MediaForm.animatedImage,
          animated: true,
          pack: PackId('pack-1'),
          spokenName: 'dancing cat',
          shortcode: ':cat:',
          tintable: true,
          locked: true,
        ),
      ),
      MediaItem(
        id: const MediaItemId('f'),
        kind: MediaItemKind.file,
        descriptor: const ContentDescriptor(
          key: ContentKey.document('doc'),
          fileName: 'report.pdf',
          mimeType: 'application/pdf',
          byteSize: 0,
          preview: ContentPreview.outline('M0 0L1 1Z', ContentSize(512, 512)),
        ),
      ),
      MediaItem(
        id: const MediaItemId.linkPreviewOf(
          '42',
          slot: LinkPreviewMediaSlot.photo,
        ),
        kind: const MediaItemKind.custom('sticker'),
        descriptor: const ContentDescriptor(key: ContentKey.unicode('👍🏻')),
      ),
    ];

    for (final item in items) {
      expect(roundTrip(item), item, reason: '$item');
    }
  });

  test('writes a bare item compactly: defaults are left out', () {
    final map = codec.encode(
      MediaItem(
        id: const MediaItemId('a'),
        descriptor: const ContentDescriptor(key: ContentKey.document('d')),
      ),
    );

    expect(map, {
      'id': 'item:a',
      'kind': 'file',
      'descriptor': {'key': 'document:d'},
    });
  });

  test('reads a kind, form or semantic kind it does not know leniently', () {
    final item = codec.decode({
      'id': 'item:a',
      'kind': 'hologram',
      'descriptor': {
        'key': 'document:d',
        'semanticKind': 'future_kind',
        'mediaForm': 'future_form',
      },
    });

    expect(item.kind, const MediaItemKind.custom('hologram'));
    expect(item.descriptor.semanticKind, SemanticKind.unknown);
    expect(item.descriptor.mediaForm, MediaForm.unknown);
  });

  test('names the field of an item it cannot read', () {
    Matcher names(String field) => throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        'message',
        contains(field),
      ),
    );
    Map<String, Object?> item(Map<String, Object?> descriptor) => {
      'id': 'item:a',
      'kind': 'photo',
      'descriptor': {'key': 'document:d', ...descriptor},
    };

    expect(() => codec.decode({'kind': 'photo'}), names('"id"'));
    expect(
      () => codec.decode({'id': 'nope', 'kind': 'photo', 'descriptor': {}}),
      names('"id"'),
    );
    expect(
      () => codec.decode({'id': 'item:a', 'kind': 'photo'}),
      names('"descriptor"'),
    );
    expect(() => codec.decode(item({'key': 'bad'})), names('"key"'));
    expect(
      () => codec.decode(
        item({
          'size': [1],
        }),
      ),
      names('"size"'),
    );
    expect(
      () => codec.decode(
        item({
          'size': [0, 5],
        }),
      ),
      names('"size"'),
    );
    expect(() => codec.decode(item({'byteSize': -1})), names('"byteSize"'));
    expect(
      () => codec.decode(item({'durationUs': '5'})),
      names('"durationUs"'),
    );
    expect(
      () => codec.decode(
        item({
          'preview': {'raster': 5},
        }),
      ),
      names('"preview"'),
    );
    expect(
      () => codec.decode(
        item({
          'preview': {'raster': '***'},
        }),
      ),
      names('"preview"'),
    );
    expect(() => codec.decode(item({'animated': 'yes'})), names('"animated"'));
    expect(
      () => codec.decode({...item(const {}), 'spoiler': 1}),
      names('"spoiler"'),
    );
  });

  group('ContentDescriptorCodec', () {
    const descriptors = ContentDescriptorCodec();
    final photo = ContentDescriptor(
      key: const ContentKey.document('photo-1'),
      mediaForm: MediaForm.still,
      size: const ContentSize(1280, 960),
      preview: ContentPreview.raster(Uint8List.fromList([255, 216, 0, 1])),
    );

    test('round-trips a descriptor alone', () {
      expect(
        descriptors.decode(
          jsonDecode(jsonEncode(descriptors.encode(photo)))
              as Map<String, Object?>,
        ),
        photo,
      );
    });

    test('is the form a media item embeds', () {
      final item = MediaItem(
        id: const MediaItemId('a1'),
        kind: MediaItemKind.photo,
        descriptor: photo,
      );
      expect(codec.encode(item)['descriptor'], descriptors.encode(photo));
    });

    test('names the field it cannot read', () {
      expect(
        () => descriptors.decode(const {
          'key': 'document:p',
          'size': [0, 1],
        }),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('"size"'),
          ),
        ),
      );
    });
  });
}
