import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_client.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_shell/panel_shell.dart';

/// The GIF page and the stickers page of the panel, wired to the app's
/// [Dependencies]: the one place that says how this host composes
/// `panel_pages`' [GifPage] and [StickersPage].
///
/// Both list what the dependencies publish (the recent ones, then the local
/// sticker corpus or Giphy's clips) and draw through the app's asset cache, so a clip or sticker plays
/// by the same pause policies as the chat's. A tap reports a pick, which the
/// chat's input set turns into a sent message.
abstract final class MediaPanelPages {
  /// Id of the GIF page in the shell.
  static const String gifId = 'gif';

  /// Id of the stickers page in the shell.
  static const String stickersId = 'stickers';

  /// What each page plays, by page id, for the texture pool to warm when the
  /// page opens: the longer side its playing leaves are drawn at, in logical
  /// pixels, and about how many a screen of it shows.
  ///
  /// A sticker is drawn [StickersPagePolicy.stickerExtent] square, about five
  /// columns by four rows on a phone; a GIF fills a row
  /// [GifRowLayout.rowExtent] tall (a wider clip is longer, mostly in the
  /// same class), about three rows of two or three.
  static const Map<String, ({double extent, int perScreen})> playingLeaves = {
    stickersId: (extent: StickersPagePolicy.stickerExtent, perScreen: 20),
    gifId: (extent: GifRowLayout.rowExtent, perScreen: 8),
  };

  /// The GIF [PanelPage]. With Giphy (an API key was given) it declares
  /// search and shows Giphy's attribution; without, it declares nothing: no
  /// search, no strip, no actions, so the bottom bar shows the type tabs
  /// alone over it.
  static PanelPage gif({required Dependencies dependencies}) {
    final search = dependencies.gifSearch;
    return PanelPage(
      id: gifId,
      tab: const PanelTab(icon: ChromeIconId.gif, labelKey: gifId),
      capabilities: search == null
          ? PageCapabilities.none
          : GifPage.searchCapabilities,
      builder: (context, host) => GifPage(
        host: host,
        source: dependencies.gifPageSource,
        assets: dependencies.assets,
        searchSource: search,
        searchSuggestions: dependencies.gifSuggestions,
        attribution: dependencies.giphy == null
            ? null
            : GiphyClient.attribution,
        previews: dependencies.previews,
      ),
    );
  }

  /// Id of the stickers page's action that makes a sticker from a photo.
  static const String createStickerId = 'create-sticker';

  /// The stickers [PanelPage]: a strip of packs over the catalogue, and with
  /// [creates] the action [createStickerId] in the bottom bar.
  static PanelPage stickers({
    required Dependencies dependencies,
    bool creates = false,
  }) => PanelPage(
    id: stickersId,
    tab: const PanelTab(icon: ChromeIconId.stickers, labelKey: stickersId),
    capabilities: creates ? _creating : StickersPagePolicy.pageCapabilities,
    builder: (context, host) {
      if (DemoConfig.scrollLab) {
        // The same controller the page obtains, so the lab marks its offset.
        ScrollLab.watchCatalog(
          host.controllers.obtain(host.pageId, CatalogPageController.new),
        );
      }
      return StickersPage(
        host: host,
        source: dependencies.stickerPageSource,
        assets: dependencies.assets,
        previews: dependencies.previews,
      );
    },
  );

  static final PageCapabilities _creating = PageCapabilities(
    search: StickersPagePolicy.pageCapabilities.search,
    searchPlacement: StickersPagePolicy.pageCapabilities.searchPlacement,
    topStrip: StickersPagePolicy.pageCapabilities.topStrip,
    actions: [
      ...StickersPagePolicy.pageCapabilities.actions,
      const PageAction(
        id: createStickerId,
        icon: ChromeIconId.addPhoto,
        semanticLabel: _createLabel,
      ),
    ],
  );

  static String _createLabel(ChromeStrings strings) => 'Создать стикер';
}
