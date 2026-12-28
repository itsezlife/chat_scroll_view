import 'dart:convert';
import 'dart:typed_data';

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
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

  test('round-trips audio with its details and its lifetime', () {
    const cover = ContentKey.document('cover');
    for (final item in [
      MediaItemFixtures.voice(),
      MediaItemFixtures.voice(waveform: Waveform(const [])),
      MediaItemFixtures.voice(lifetime: MediaLifetime.once),
      MediaItemFixtures.audio(),
      MediaItemFixtures.audio(cover: cover),
      MediaItemFixtures.audio(title: null, performer: null),
      MediaItemFixtures.round(),
      MediaItemFixtures.round(lifetime: const MediaLifetime.seconds(30)),
    ]) {
      expect(roundTrip(item), item, reason: '$item');
    }
  });

  test('writes audio details and a lifetime in their documented form', () {
    expect(
      codec.encode(
        MediaItem(
          id: const MediaItemId('a'),
          descriptor: const ContentDescriptor(key: ContentKey.document('d')),
          lifetime: MediaLifetime.once,
          audio: AudioDetails.voice(Waveform(const [1, 2, 3])),
        ),
      ),
      {
        'id': 'item:a',
        'kind': 'voice',
        'lifetime': 'once',
        'audio': {'type': 'voice', 'waveform': 'AQID'},
        'descriptor': {'key': 'document:d'},
      },
    );
    expect(
      codec.encode(
        MediaItem(
          id: const MediaItemId('a'),
          descriptor: const ContentDescriptor(key: ContentKey.document('d')),
          lifetime: const MediaLifetime.seconds(5),
          audio: const AudioDetails.track(
            title: 'Morning',
            cover: ContentKey.document('c'),
          ),
        ),
      ),
      {
        'id': 'item:a',
        'kind': 'audio',
        'lifetime': 5,
        'audio': {'type': 'track', 'title': 'Morning', 'cover': 'document:c'},
        'descriptor': {'key': 'document:d'},
      },
    );
  });

  test('a record written before audio details reads back unchanged', () {
    const record = {
      'id': 'item:a',
      'kind': 'video',
      'spoiler': true,
      'descriptor': {'key': 'document:d', 'durationUs': 5000000},
    };
    final item = codec.decode(record);

    expect(item.audio, isNull);
    expect(item.lifetime, MediaLifetime.none);
    expect(codec.encode(item), record);
  });

  test('details it does not know, or of a kind it does not know, are none', () {
    Map<String, Object?> record(String kind, Map<String, Object?> audio) => {
      'id': 'item:a',
      'kind': kind,
      'audio': audio,
      'descriptor': {'key': 'document:d'},
    };
    expect(codec.decode(record('audio', {'type': 'score'})).audio, isNull);
    expect(
      codec.decode(record('podcast', {'type': 'track', 'title': 'T'})).audio,
      isNull,
    );
  });

  test('names the audio field it cannot read', () {
    final bad = <(String, Map<String, Object?>)>[
      ('"lifetime"', {'kind': 'voice', 'lifetime': 'twice'}),
      ('"lifetime"', {'kind': 'voice', 'lifetime': 0}),
      ('"audio"', {'kind': 'voice', 'audio': 5}),
      ('"type"', {'kind': 'voice', 'audio': <String, Object?>{}}),
      (
        '"audio"',
        {
          'kind': 'voice',
          'audio': {'type': 'track', 'performer': 'The Larks'},
        },
      ),
      (
        '"waveform"',
        {
          'kind': 'voice',
          'audio': {'type': 'voice'},
        },
      ),
      (
        '"waveform"',
        {
          'kind': 'voice',
          'audio': {'type': 'voice', 'waveform': '***'},
        },
      ),
      (
        '"cover"',
        {
          'kind': 'audio',
          'audio': {'type': 'track', 'cover': 'nope'},
        },
      ),
      (
        '"title"',
        {
          'kind': 'audio',
          'audio': {'type': 'track', 'title': 5},
        },
      ),
    ];
    for (final (field, record) in bad) {
      expect(
        () => codec.decode({
          'id': 'item:a',
          'descriptor': {'key': 'document:d'},
          ...record,
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains(field),
          ),
        ),
        reason: '$record',
      );
    }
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
