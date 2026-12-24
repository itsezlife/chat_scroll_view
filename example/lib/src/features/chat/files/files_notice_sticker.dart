import 'package:chat_scroll_view_example/src/features/chat/data/lottie_sticker_pack.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The demo's picture over the attach pages' empty states: a sticker of the
/// bundled pack, in the square the page gives it.
class FilesNoticeSticker extends StatelessWidget {
  /// The [sticker]; [of] and [ofGallery] pick it by the state.
  const FilesNoticeSticker(this.sticker, {super.key});

  /// The picture of [notice]: a sticker where there are no files or no match,
  /// the page's own glyph (null) where something is wrong.
  static Widget? of(BuildContext context, FileBrowserNotice notice) =>
      switch (notice) {
        FileBrowserNotice$NoFiles() ||
        FileBrowserNotice$EmptyFolder() => FilesNoticeSticker(_empty),
        FileBrowserNotice$NoResults() => FilesNoticeSticker(_notFound),
        FileBrowserNotice$SearchFailed() ||
        FileBrowserNotice$NoAccess() => null,
      };

  /// The picture of the photo library's [status]: a sticker where there is
  /// nothing to show, the page's own glyph (null) where a read went wrong or
  /// the chat takes no media.
  static Widget? ofGallery(BuildContext context, LibraryPickerStatus status) =>
      switch (status) {
        LibraryPickerDenied() ||
        LibraryPickerRestricted() ||
        LibraryPickerEmpty() => FilesNoticeSticker(_empty),
        LibraryPickerUndetermined() ||
        LibraryPickerLoading() ||
        LibraryPickerFailed() ||
        LibraryPickerNotAllowed() => null,
      };

  /// The sticker's content.
  final ContentKey sticker;

  // By place in the pack: the hopping dots where files are waited for, the
  // ball where a search went past everything.
  static final ContentKey _empty = LottieStickerPack.stickers.last.key;
  static final ContentKey _notFound = LottieStickerPack.stickers.first.key;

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
