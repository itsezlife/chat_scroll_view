/// The content library on the wire.
///
/// **Seam:** the DTOs' `fromJson` over the library functions' answers.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_library_dto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../support/backend_payloads.dart';

void main() {
  test('a page of the packs a user has', () {
    final dto = BackendInstalledPacksDto.fromJson(const {
      'packs': [
        {'id': 'cats', 'title': 'Cats'},
        {'id': 'dogs', 'title': 'Dogs'},
      ],
      'next_cursor': '1',
    });
    expect(
      [for (final pack in dto.packs) (pack.id, pack.title)],
      [('cats', 'Cats'), ('dogs', 'Dogs')],
    );
    expect(dto.nextCursor, '1');
  });

  test('a pack, and every fact of what it holds', () {
    final dto = BackendPackDto.fromJson(BackendPayloads.pack());
    expect(
      (dto.id, dto.kind, dto.title, dto.cover, dto.official),
      ('dogs', BackendPackKind.stickers, 'Dogs', 'document:corgi', true),
    );
    final item = dto.items.single;
    expect(
      (item.key, item.semanticKind, item.mediaForm, item.packId, item.emoji),
      ('document:corgi', 'sticker', 'video', 'dogs', '\u{1F415}'),
    );
    expect(
      (item.animated, item.tintable, item.locked, item.streamable),
      (true, true, true, true),
    );
    expect(
      (item.width, item.height, item.byteSize, item.durationMs),
      (512, 256, 20480, 1500),
    );
    expect(
      (item.spokenName, item.shortcode, item.fileName, item.mimeType),
      ('a corgi', ':corgi:', 'corgi.webm', 'video/webm'),
    );
  });

  test('a page of content, an item with nothing but its key and kind', () {
    final dto = BackendContentPageDto.fromJson({
      'items': [BackendPayloads.bareItem()],
      'next_cursor': null,
    });
    expect(dto.nextCursor, isNull);
    final item = dto.items.single;
    expect(item.key, 'document:wave');
    expect([
      item.width,
      item.byteSize,
      item.preview,
      item.packId,
      item.emoji,
    ], everyElement(isNull));
  });

  test('a preview, of either form', () {
    BackendContentPreviewDto? of(Map<String, dynamic> preview) =>
        BackendContentItemDto.fromJson(
          BackendPayloads.contentItem(preview: preview),
        ).preview;
    expect(of({'raster': 'AQI='})?.raster, 'AQI=');
    final outline = of({'outline': 'M0 0z', 'width': 512, 'height': 510})!;
    expect(
      (outline.outline, outline.width, outline.height),
      ('M0 0z', 512, 510),
    );
  });

  test('where a file is', () {
    final dto = BackendContentFileDto.fromJson(const {
      'path': 'dogs/corgi.webm',
      'byte_size': 20480,
    });
    expect((dto.path, dto.byteSize), ('dogs/corgi.webm', 20480));
  });

  final malformed = throwsA(isA<CheckedFromJsonException>());

  test('a pack of a kind this build does not know says so; one without its '
      'items is malformed', () {
    expect(
      BackendPackDto.fromJson({
        ...BackendPayloads.pack(),
        'kind': 'sounds',
      }).kind,
      BackendPackKind.unknown,
    );
    expect(
      () => BackendPackDto.fromJson(BackendPayloads.pack()..remove('items')),
      malformed,
    );
  });

  test('a file without its length is malformed', () {
    expect(
      () => BackendContentFileDto.fromJson(const {
        'path': 'a',
        'byte_size': null,
      }),
      malformed,
    );
  });
}
