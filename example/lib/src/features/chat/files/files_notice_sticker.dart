import 'package:chat_scroll_view_example/src/features/chat/data/lottie_sticker_pack.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The demo's empty states of the Files page: a sticker of the bundled pack
/// over the page's own words, in the place the browser gives them.
class FilesNoticeSticker extends StatelessWidget {
  /// The state [notice], in [style]'s measures.
  const FilesNoticeSticker({
    required this.notice,
    required this.style,
    super.key,
  });

  /// What the browser has nothing to show for.
  final FileBrowserNotice notice;

  /// The measures of the browser's platform.
  final FileNoticeStyle style;

  // By place in the pack: the hopping dots where files are waited for, the
  // ball where a search went past everything.
  static final ContentKey _empty = LottieStickerPack.stickers.last.key;
  static final ContentKey _notFound = LottieStickerPack.stickers.first.key;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context).files;
    final tokens = ChromeThemeScope.attachOf(context).files;
    final text = ChromeTypography.of(context);
    final (sticker, words) = switch (notice) {
      FileBrowserNotice$NoResults(:final query) => (
        _notFound,
        (title: strings.noResultsTitle, text: strings.noResultsText(query)),
      ),
      FileBrowserNotice$EmptyFolder() => (_empty, strings.emptyFolder),
      FileBrowserNotice$NoFiles() ||
      FileBrowserNotice$NoAccess() => (_empty, strings.noFiles),
    };
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: style.inset,
        vertical: style.titleGap,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Smaller where the keyboard leaves little room.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox.square(
                dimension: style.glyphExtent,
                child: ExcludeSemantics(
                  child: ContentAssetView(
                    content: sticker,
                    preset: ContentAssetPresets.emojiSticker(
                      extent: style.glyphExtent,
                      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: style.titleGap),
          Text(
            words.title,
            style: text.merge(style.titleStyle).copyWith(color: tokens.name),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: style.textGap),
          Text(
            words.text,
            style: text.merge(style.textStyle).copyWith(color: tokens.subtitle),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
