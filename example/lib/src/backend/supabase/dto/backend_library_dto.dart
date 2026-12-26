// The content library on the backend, field for field: packs, what they
// hold, where a file is. snake_case keys, checked decoding.

import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'backend_library_dto.g.dart';

const JsonSerializable _$answer = JsonSerializable(
  fieldRename: FieldRename.snake,
  createToJson: false,
  checked: true,
);

/// What a pack holds.
enum BackendPackKind {
  /// Stickers.
  stickers,

  /// Stickers put over a face.
  masks,

  /// Custom emoji.
  emoji,

  /// A kind this build does not know: told by what the pack holds.
  unknown,
}

/// A page of the user's packs (`get_installed_packs`).
@immutable
@_$answer
final class BackendInstalledPacksDto {
  /// See the fields.
  const BackendInstalledPacksDto({required this.packs, this.nextCursor});

  /// Decodes a page.
  factory BackendInstalledPacksDto.fromJson(Map<String, dynamic> json) =>
      _$BackendInstalledPacksDtoFromJson(json);

  /// The packs, in the user's order.
  final List<BackendPackHeaderDto> packs;

  /// What asks for the next page; null on the last.
  final String? nextCursor;
}

/// A pack as the list names it.
@immutable
@_$answer
final class BackendPackHeaderDto {
  /// See the fields.
  const BackendPackHeaderDto({required this.id, required this.title});

  /// Decodes a pack's name.
  factory BackendPackHeaderDto.fromJson(Map<String, dynamic> json) =>
      _$BackendPackHeaderDtoFromJson(json);

  /// The pack's id.
  final String id;

  /// Its title.
  final String title;
}

/// A pack with everything in it (`get_pack`).
@immutable
@_$answer
final class BackendPackDto {
  /// See the fields.
  const BackendPackDto({
    required this.id,
    required this.kind,
    required this.title,
    required this.official,
    required this.items,
    this.cover,
  });

  /// Decodes a pack.
  factory BackendPackDto.fromJson(Map<String, dynamic> json) =>
      _$BackendPackDtoFromJson(json);

  /// The pack's id.
  final String id;

  /// What it holds.
  @JsonKey(unknownEnumValue: BackendPackKind.unknown)
  final BackendPackKind kind;

  /// Its title.
  final String title;

  /// Whether the platform itself publishes it.
  final bool official;

  /// What it holds, in its order.
  final List<BackendContentItemDto> items;

  /// The key of the content that stands for it; null for its first.
  final String? cover;
}

/// A page of content (`get_pack_contents`, `search_content`).
@immutable
@_$answer
final class BackendContentPageDto {
  /// See the fields.
  const BackendContentPageDto({required this.items, this.nextCursor});

  /// Decodes a page.
  factory BackendContentPageDto.fromJson(Map<String, dynamic> json) =>
      _$BackendContentPageDtoFromJson(json);

  /// The content, in the server's order.
  final List<BackendContentItemDto> items;

  /// What asks for the next page; null on the last.
  final String? nextCursor;
}

/// A piece of content, as every answer carries it.
@immutable
@_$answer
final class BackendContentItemDto {
  /// See the fields.
  const BackendContentItemDto({
    required this.key,
    required this.semanticKind,
    required this.mediaForm,
    required this.animated,
    required this.tintable,
    required this.locked,
    required this.streamable,
    this.width,
    this.height,
    this.byteSize,
    this.durationMs,
    this.preview,
    this.spokenName,
    this.shortcode,
    this.packId,
    this.fileName,
    this.mimeType,
    this.emoji,
  });

  /// Decodes a piece of content.
  factory BackendContentItemDto.fromJson(Map<String, dynamic> json) =>
      _$BackendContentItemDtoFromJson(json);

  /// The content key, encoded.
  final String key;

  /// What it is to the user; a text, for a kind a newer server knows.
  final String semanticKind;

  /// How it renders; a text, as [semanticKind].
  final String mediaForm;

  /// Whether it moves.
  final bool animated;

  /// Whether it takes the text's colour.
  final bool tintable;

  /// Whether using it is gated.
  final bool locked;

  /// Whether it plays while it downloads.
  final bool streamable;

  /// Its width, in pixels.
  final int? width;

  /// Its height, in pixels.
  final int? height;

  /// How long its file is.
  final int? byteSize;

  /// How long it plays.
  final int? durationMs;

  /// What is drawn before its file is there.
  final BackendContentPreviewDto? preview;

  /// The name read aloud for it.
  final String? spokenName;

  /// Its short code in typed text.
  final String? shortcode;

  /// The pack it is of.
  final String? packId;

  /// The name of its file.
  final String? fileName;

  /// The type of its file.
  final String? mimeType;

  /// The emoji it stands for.
  final String? emoji;
}

/// A preview: [raster], or [outline] in a box of [width] by [height].
@immutable
@_$answer
final class BackendContentPreviewDto {
  /// See the fields.
  const BackendContentPreviewDto({
    this.raster,
    this.outline,
    this.width,
    this.height,
  });

  /// Decodes a preview.
  factory BackendContentPreviewDto.fromJson(Map<String, dynamic> json) =>
      _$BackendContentPreviewDtoFromJson(json);

  /// A tiny encoded image, in base64.
  final String? raster;

  /// SVG path data.
  final String? outline;

  /// The width of the outline's box.
  final int? width;

  /// The height of the outline's box.
  final int? height;
}

/// Where a file is in the library's bucket (`get_content_file`).
@immutable
@_$answer
final class BackendContentFileDto {
  /// See the fields.
  const BackendContentFileDto({required this.path, required this.byteSize});

  /// Decodes a file's place.
  factory BackendContentFileDto.fromJson(Map<String, dynamic> json) =>
      _$BackendContentFileDtoFromJson(json);

  /// Its path in the bucket.
  final String path;

  /// How long it is.
  final int byteSize;
}
