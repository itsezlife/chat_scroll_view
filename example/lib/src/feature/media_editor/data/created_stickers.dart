import 'package:attach_model/attach_model.dart' show EditFile;
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditFiles, EditSource$File;

/// The stickers the user made in the media editor, as content: a still, or a
/// video sticker with its still as the thumbnail, under a document key that
/// names its file.
///
/// The demo has no server to give them to: only this device knows them.
abstract final class CreatedStickers {
  static const String _prefix = 'created-sticker:';

  /// The name a sticker is read aloud as, and its message's preview.
  static const String spokenName = 'Стикер';

  /// The content key of [sticker].
  static ContentKey keyOf(KeptPicture sticker) =>
      ContentKey.document('$_prefix${_shownOf(sticker).name}');

  static EditFile _shownOf(KeptPicture sticker) =>
      sticker.animation ?? sticker.file;

  /// Whether [key] is a created sticker's, one that is gone included.
  static bool isKey(ContentKey key) =>
      key is ContentKey$Document && key.id.startsWith(_prefix);

  /// What the app knows of [sticker].
  static ContentDescriptor descriptorOf(KeptPicture sticker) =>
      ContentDescriptor(
        key: keyOf(sticker),
        semanticKind: SemanticKind.sticker,
        mediaForm: switch (sticker.animation) {
          null => MediaForm.still,
          _ => MediaForm.video,
        },
        animated: sticker.animation != null,
        thumbnail: switch (sticker.animation) {
          null => null,
          _ => ThumbnailRef(sticker.file.name),
        },
        size: ContentSize(sticker.width, sticker.height),
        spokenName: spokenName,
      );

  /// The descriptor of [key] when it is a sticker of [record].
  static ContentDescriptor? describe(KeptEditsRecord record, ContentKey key) {
    if (!isKey(key)) return null;
    for (final sticker in record.stickers) {
      if (keyOf(sticker) == key) return descriptorOf(sticker);
    }
    return null;
  }

  /// A fetcher that reads the stickers from [files] and sends every other key
  /// on to [otherwise].
  static ContentFetcher fetcher(
    EditFiles files, {
    required ContentFetcher otherwise,
  }) => _CreatedStickerFetcher(files, otherwise);

  static RecipeAssetId? _fileOf(MediaKey key) => switch (key.contentKey) {
    ContentKey$Document(:final id) when id.startsWith(_prefix) => switch (id
        .substring(_prefix.length)) {
      final name when RecipeAssetId.isValid(name) => RecipeAssetId(name),
      _ => null,
    },
    _ => null,
  };
}

final class _CreatedStickerFetcher implements ContentFetcher {
  _CreatedStickerFetcher(this._files, this._otherwise);

  final EditFiles _files;
  final ContentFetcher _otherwise;

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    final shown = CreatedStickers._fileOf(request.descriptor.key);
    if (shown == null) return _otherwise.fetch(request);
    final file = switch ((request.part, request.descriptor.thumbnail)) {
      (FetchPart.thumbnail, MediaThumbnailRef(:final value))
          when RecipeAssetId.isValid(value) =>
        RecipeAssetId(value),
      _ => shown,
    };
    return switch (_files.sourceOf(file)) {
      EditSource$File(:final path) => FetchedContent.file(path),
      _ => throw FetchFailure.permanent('no file ${file.value}'),
    };
  }

  @override
  bool needsDownload(MediaKey key) =>
      CreatedStickers._fileOf(key) == null && _otherwise.needsDownload(key);
}
