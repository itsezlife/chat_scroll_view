/// The backend's packs and content as the domain's, and what each part the
/// build cannot read comes to.
///
/// **Seam:** `BackendLibraryAdapter` over decoded DTOs.
library;

import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_library_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_library_dto.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_payloads.dart';

ContentDescriptor _described(Map<String, dynamic> json) =>
    BackendLibraryAdapter.contentOf([
      BackendContentItemDto.fromJson(json),
    ]).single;

void main() {
  test('a pack with every fact of its content', () {
    final pack = BackendLibraryAdapter.packOf(
      BackendPackDto.fromJson(BackendPayloads.pack()),
    );
    expect(
      pack,
      Pack(
        id: const PackId('dogs'),
        kind: PackKind.stickers,
        title: 'Dogs',
        cover: const ContentKey.document('corgi'),
        official: true,
        items: const [
          ContentDescriptor(
            key: ContentKey.document('corgi'),
            semanticKind: SemanticKind.sticker,
            mediaForm: MediaForm.video,
            animated: true,
            tintable: true,
            locked: true,
            streamable: true,
            size: ContentSize(512, 256),
            byteSize: 20480,
            duration: Duration(milliseconds: 1500),
            spokenName: 'a corgi',
            shortcode: ':corgi:',
            pack: PackId('dogs'),
            fileName: 'corgi.webm',
            mimeType: 'video/webm',
            emoji: '\u{1F415}',
          ),
        ],
      ),
    );
  });

  test('each kind of pack', () {
    expect(
      [
        for (final kind in ['stickers', 'masks', 'emoji'])
          BackendLibraryAdapter.packOf(
            BackendPackDto.fromJson({...BackendPayloads.pack(), 'kind': kind}),
          ).kind,
      ],
      [PackKind.stickers, PackKind.masks, PackKind.emoji],
    );
  });

  test('a pack of a kind this build does not know is one of what it holds', () {
    PackKind of(List<String> kinds) => BackendLibraryAdapter.packOf(
      BackendPackDto.fromJson({
        ...BackendPayloads.pack(),
        'kind': 'sounds',
        'items': [
          for (final kind in kinds)
            {...BackendPayloads.bareItem(), 'semantic_kind': kind},
        ],
      }),
    ).kind;

    expect(of(['custom_emoji']), PackKind.emoji);
    expect(of(['sticker']), PackKind.stickers);
    expect(of(['sound']), PackKind.stickers);
    expect(of([]), PackKind.stickers);
  });

  test('content of which little is told', () {
    expect(
      _described(BackendPayloads.bareItem()),
      const ContentDescriptor(
        key: ContentKey.document('wave'),
        semanticKind: SemanticKind.gif,
        mediaForm: MediaForm.still,
      ),
    );
  });

  test('a page, with where the next one starts', () {
    final page = BackendLibraryAdapter.pageOf(
      BackendContentPageDto.fromJson({
        'items': [BackendPayloads.bareItem()],
        'next_cursor': '7',
      }),
    );
    expect(page.items.single.key, const ContentKey.document('wave'));
    expect(page.next, const PageToken('7'));
    final last = BackendLibraryAdapter.installedOf(
      BackendInstalledPacksDto.fromJson(const {
        'packs': [
          {'id': 'dogs', 'title': 'Dogs'},
        ],
        'next_cursor': null,
      }),
    );
    expect(last.items, [(id: const PackId('dogs'), title: 'Dogs')]);
    expect(last.next, isNull);
  });

  test('previews: an image, an outline, and one that is neither, is not '
      'base64 or has no box is none', () {
    ContentPreview? of(Map<String, dynamic> preview) =>
        _described(BackendPayloads.contentItem(preview: preview)).preview;
    expect(
      of({'raster': 'AQI='}),
      ContentPreview.raster(Uint8List.fromList([1, 2])),
    );
    expect(
      of({'outline': 'M0 0z', 'width': 512, 'height': 510}),
      const ContentPreview.outline('M0 0z', ContentSize(512, 510)),
    );
    expect(of({}), isNull);
    expect(of({'raster': '?'}), isNull);
    expect(of({'outline': 'M0 0z'}), isNull);
    expect(of({'outline': 'M0 0z', 'width': 0, 'height': 5}), isNull);
  });

  test('a kind and a form of a newer server read as unknown, a key of one is '
      'left out and the rest kept', () {
    final odd = _described({
      ...BackendPayloads.bareItem(),
      'semantic_kind': 'sound',
      'media_form': 'hologram',
    });
    expect(odd.semanticKind, SemanticKind.unknown);
    expect(odd.mediaForm, MediaForm.unknown);

    expect(
      BackendLibraryAdapter.contentOf([
        BackendContentItemDto.fromJson({
          ...BackendPayloads.bareItem(),
          'key': 'sound:1',
        }),
        BackendContentItemDto.fromJson(BackendPayloads.bareItem()),
      ]).map((item) => item.key),
      [const ContentKey.document('wave')],
    );
  });

  test('the reactions, in order, those that are no emoji left out', () {
    expect(
      BackendLibraryAdapter.reactionsOf([
        'unicode:2764-FE0F',
        'sound:1',
        'document:7',
        'unicode:1F44D',
      ]).order,
      const [Reaction.emoji('❤️'), Reaction.emoji('👍')],
    );
  });
}
