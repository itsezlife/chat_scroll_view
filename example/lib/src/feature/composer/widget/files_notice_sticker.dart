import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The app's picture over the attach pages' empty states: a sticker of the
/// account's packs, in the square the page gives it.
class FilesNoticeSticker extends StatelessWidget {
  /// The [sticker]; [of] and [ofGallery] pick it by the state.
  const FilesNoticeSticker(this.sticker, {super.key});

  /// The picture of [notice], of [stickers]: a sticker where there are no files or no match,
  /// the page's own glyph (null) where something is wrong or the device
  /// holds no sticker yet.
  static Widget? of(NoticeStickers? stickers, FileBrowserNotice notice) =>
      switch (notice) {
        _ when stickers == null => null,
        FileBrowserNotice$NoFiles() ||
        FileBrowserNotice$EmptyFolder() => FilesNoticeSticker(stickers.empty),
        FileBrowserNotice$NoResults() => FilesNoticeSticker(stickers.notFound),
        FileBrowserNotice$SearchFailed() ||
        FileBrowserNotice$NoAccess() => null,
      };

  /// The picture of the photo library's [status], of [stickers]: a sticker where there is
  /// nothing to show, the page's own glyph (null) where a read went wrong or
  /// the chat takes no media, or the device holds no sticker yet.
  static Widget? ofGallery(
    NoticeStickers? stickers,
    LibraryPickerStatus status,
  ) => switch (status) {
    _ when stickers == null => null,
    LibraryPickerDenied() ||
    LibraryPickerRestricted() ||
    LibraryPickerEmpty() => FilesNoticeSticker(stickers.empty),
    LibraryPickerUndetermined() ||
    LibraryPickerLoading() ||
    LibraryPickerFailed() ||
    LibraryPickerNotAllowed() => null,
  };

  /// The sticker's content.
  final ContentKey sticker;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ContentAssetView(
      content: sticker,
      preset: ContentAssetPresets.emojiSticker(
        extent: constraints.biggest.shortestSide,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
    ),
  );
}
