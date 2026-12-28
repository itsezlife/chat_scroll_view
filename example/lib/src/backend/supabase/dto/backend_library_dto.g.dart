// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backend_library_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BackendInstalledPacksDto _$BackendInstalledPacksDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendInstalledPacksDto', json, ($checkedConvert) {
  final val = BackendInstalledPacksDto(
    packs: $checkedConvert(
      'packs',
      (v) => (v as List<dynamic>)
          .map((e) => BackendPackHeaderDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    ),
    nextCursor: $checkedConvert('next_cursor', (v) => v as String?),
  );
  return val;
}, fieldKeyMap: const {'nextCursor': 'next_cursor'});

BackendPackHeaderDto _$BackendPackHeaderDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendPackHeaderDto', json, ($checkedConvert) {
  final val = BackendPackHeaderDto(
    id: $checkedConvert('id', (v) => v as String),
    title: $checkedConvert('title', (v) => v as String),
  );
  return val;
});

BackendPackDto _$BackendPackDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendPackDto', json, ($checkedConvert) {
      final val = BackendPackDto(
        id: $checkedConvert('id', (v) => v as String),
        kind: $checkedConvert(
          'kind',
          (v) => $enumDecode(
            _$BackendPackKindEnumMap,
            v,
            unknownValue: BackendPackKind.unknown,
          ),
        ),
        title: $checkedConvert('title', (v) => v as String),
        official: $checkedConvert('official', (v) => v as bool),
        items: $checkedConvert(
          'items',
          (v) => (v as List<dynamic>)
              .map(
                (e) =>
                    BackendContentItemDto.fromJson(e as Map<String, dynamic>),
              )
              .toList(),
        ),
        cover: $checkedConvert('cover', (v) => v as String?),
      );
      return val;
    });

const _$BackendPackKindEnumMap = {
  BackendPackKind.stickers: 'stickers',
  BackendPackKind.masks: 'masks',
  BackendPackKind.emoji: 'emoji',
  BackendPackKind.unknown: 'unknown',
};

BackendContentPageDto _$BackendContentPageDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendContentPageDto', json, ($checkedConvert) {
  final val = BackendContentPageDto(
    items: $checkedConvert(
      'items',
      (v) => (v as List<dynamic>)
          .map((e) => BackendContentItemDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    ),
    nextCursor: $checkedConvert('next_cursor', (v) => v as String?),
  );
  return val;
}, fieldKeyMap: const {'nextCursor': 'next_cursor'});

BackendContentItemDto _$BackendContentItemDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'BackendContentItemDto',
  json,
  ($checkedConvert) {
    final val = BackendContentItemDto(
      key: $checkedConvert('key', (v) => v as String),
      semanticKind: $checkedConvert('semantic_kind', (v) => v as String),
      mediaForm: $checkedConvert('media_form', (v) => v as String),
      animated: $checkedConvert('animated', (v) => v as bool),
      tintable: $checkedConvert('tintable', (v) => v as bool),
      locked: $checkedConvert('locked', (v) => v as bool),
      streamable: $checkedConvert('streamable', (v) => v as bool),
      width: $checkedConvert('width', (v) => (v as num?)?.toInt()),
      height: $checkedConvert('height', (v) => (v as num?)?.toInt()),
      byteSize: $checkedConvert('byte_size', (v) => (v as num?)?.toInt()),
      durationMs: $checkedConvert('duration_ms', (v) => (v as num?)?.toInt()),
      preview: $checkedConvert(
        'preview',
        (v) => v == null
            ? null
            : BackendContentPreviewDto.fromJson(v as Map<String, dynamic>),
      ),
      spokenName: $checkedConvert('spoken_name', (v) => v as String?),
      shortcode: $checkedConvert('shortcode', (v) => v as String?),
      packId: $checkedConvert('pack_id', (v) => v as String?),
      fileName: $checkedConvert('file_name', (v) => v as String?),
      mimeType: $checkedConvert('mime_type', (v) => v as String?),
      emoji: $checkedConvert('emoji', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'semanticKind': 'semantic_kind',
    'mediaForm': 'media_form',
    'byteSize': 'byte_size',
    'durationMs': 'duration_ms',
    'spokenName': 'spoken_name',
    'packId': 'pack_id',
    'fileName': 'file_name',
    'mimeType': 'mime_type',
  },
);

BackendContentPreviewDto _$BackendContentPreviewDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendContentPreviewDto', json, ($checkedConvert) {
  final val = BackendContentPreviewDto(
    raster: $checkedConvert('raster', (v) => v as String?),
    outline: $checkedConvert('outline', (v) => v as String?),
    width: $checkedConvert('width', (v) => (v as num?)?.toInt()),
    height: $checkedConvert('height', (v) => (v as num?)?.toInt()),
  );
  return val;
});

BackendContentFileDto _$BackendContentFileDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendContentFileDto', json, ($checkedConvert) {
  final val = BackendContentFileDto(
    path: $checkedConvert('path', (v) => v as String),
    byteSize: $checkedConvert('byte_size', (v) => (v as num).toInt()),
  );
  return val;
}, fieldKeyMap: const {'byteSize': 'byte_size'});
