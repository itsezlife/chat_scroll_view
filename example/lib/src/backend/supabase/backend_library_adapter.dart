import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/library_sources.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_library_dto.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:content_model/content_model.dart';
import 'package:l/l.dart';

/// The backend's packs and content as the domain's.
///
/// What a newer server says and this build does not know costs that part
/// alone: content of a key of another form is left out, its kind or media form
/// reads as unknown, a preview of another form is none, and a pack of another
/// kind is one of what it holds: of custom emoji, else of stickers.
abstract final class BackendLibraryAdapter {
  /// A page of the user's packs.
  static LibraryPage<PackHeader> installedOf(BackendInstalledPacksDto dto) =>
      LibraryPage([
        for (final pack in dto.packs) (id: PackId(pack.id), title: pack.title),
      ], next: _tokenOf(dto.nextCursor));

  /// A pack.
  static Pack packOf(BackendPackDto dto) {
    final items = contentOf(dto.items);
    return Pack(
      id: PackId(dto.id),
      kind: switch (dto.kind) {
        BackendPackKind.stickers => PackKind.stickers,
        BackendPackKind.masks => PackKind.masks,
        BackendPackKind.emoji => PackKind.emoji,
        BackendPackKind.unknown => switch (items.firstOrNull?.semanticKind) {
          SemanticKind.customEmoji => PackKind.emoji,
          _ => PackKind.stickers,
        },
      },
      title: dto.title,
      cover: ContentKey.tryParse(dto.cover),
      official: dto.official,
      items: items,
    );
  }

  /// A page of content.
  static LibraryPage<ContentDescriptor> pageOf(BackendContentPageDto dto) =>
      LibraryPage(contentOf(dto.items), next: _tokenOf(dto.nextCursor));

  /// Pieces of content, in their order.
  static List<ContentDescriptor> contentOf(List<BackendContentItemDto> dtos) =>
      [
        for (final dto in dtos)
          if (ContentKey.tryParse(dto.key) case final key?)
            ContentDescriptor(
              key: key,
              semanticKind: SemanticKind.fromValue(dto.semanticKind),
              mediaForm: MediaForm.fromValue(dto.mediaForm),
              animated: dto.animated,
              tintable: dto.tintable,
              locked: dto.locked,
              size: _sizeOf(dto.width, dto.height),
              byteSize: dto.byteSize,
              duration: switch (dto.durationMs) {
                final ms? => Duration(milliseconds: ms),
                null => null,
              },
              streamable: dto.streamable,
              preview: _previewOf(dto.preview),
              spokenName: dto.spokenName,
              shortcode: dto.shortcode,
              pack: switch (dto.packId) {
                final pack? => PackId(pack),
                null => null,
              },
              fileName: dto.fileName,
              mimeType: dto.mimeType,
              emoji: dto.emoji,
            ),
      ];

  /// The reactions there are, each named by its key; one that is no emoji is
  /// left out.
  static AvailableReactions reactionsOf(List<String> keys) =>
      AvailableReactions([
        for (final key in keys.map(ContentKey.tryParse))
          if (key != null) Reaction.ofKey(key),
      ]);

  static PageToken? _tokenOf(String? cursor) => switch (cursor) {
    final cursor? => PageToken(cursor),
    null => null,
  };

  static ContentSize? _sizeOf(int? width, int? height) =>
      switch ((width, height)) {
        (final width?, final height?) when width > 0 && height > 0 =>
          ContentSize(width, height),
        _ => null,
      };

  static ContentPreview? _previewOf(BackendContentPreviewDto? dto) {
    switch (dto) {
      case BackendContentPreviewDto(:final raster?):
        try {
          return ContentPreview.raster(base64Decode(raster));
        } on FormatException catch (error, stackTrace) {
          // A stand-in alone: the content is drawn without it.
          l.w('A preview was no image: $error', stackTrace);
          return null;
        }
      case BackendContentPreviewDto(
        :final outline?,
        :final width,
        :final height,
      ):
        return switch (_sizeOf(width, height)) {
          final box? => ContentPreview.outline(outline, box),
          null => null,
        };
      case _:
        return null;
    }
  }
}
