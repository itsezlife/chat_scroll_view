/// The shared page scaffold of the panel.
///
/// [CatalogPage] is the widget every catalogue page composes: it hosts the
/// `panel_catalog` viewport on the collections of a `CollectionSource`, loads
/// sections as they come near, shows search results for the shell's query,
/// reports picks and scroll activity to the shell, binds the keys of roving
/// focus and hands the catalogue's motion and visible band to a glyph bake
/// through a [BakeActivityPort]. A [CatalogPagePolicy] answers what depends on
/// the kind of content (section geometry, leaf facts and tag, pick, long press,
/// top strip, declared actions), so a page is a thin composition of a source
/// and a policy.
///
/// Depends on `panel_shell`, `panel_catalog`, `content_assets`, `glyph_atlas`,
/// `mpx_core`, `content_model`, `chrome_foundation` and `viewport_scroll`;
/// never on a data payload, codec or fetcher
/// (`scripts/check` enforces that). Fakes and the [BakeActivityPort] contract
/// are in `package:panel_pages/testing.dart`.
library;

export 'src/atlas/glyph_atlas_host.dart';
export 'src/atlas/glyph_plan.dart';
export 'src/bake/bake_activity_port.dart';
export 'src/bake/catalog_bake_forwarder.dart';
export 'src/bake/glyph_atlas_bake_port.dart';
export 'src/emoji/emoji_categories.dart';
export 'src/emoji/emoji_category_strip.dart';
export 'src/emoji/emoji_page.dart';
export 'src/emoji/emoji_page_policy.dart';
export 'src/emoji/emoji_tab_icons.dart';
export 'src/emoji/emoji_tone_picker.dart';
export 'src/emoji/emoji_variant_picker.dart';
export 'src/gifs/gif_page.dart';
export 'src/gifs/gif_row_layout.dart';
export 'src/input/catalog_keyboard_focus.dart';
export 'src/menu/catalog_context_menu.dart';
export 'src/menu/catalog_menu_icons.dart';
export 'src/pack_sheet/emoji_pack_sheet.dart';
export 'src/pack_sheet/pack_sheet.dart' hide PackSheetBottomBar;
export 'src/pack_sheet/pack_sheet_action.dart';
export 'src/pack_sheet/sticker_pack_sheet.dart';
export 'src/page/catalog_page.dart';
export 'src/page/catalog_page_controller.dart';
export 'src/page/catalog_page_model.dart';
export 'src/page/catalog_strip.dart';
export 'src/policy/catalog_page_policy.dart';
export 'src/policy/catalog_pointer_policy.dart';
export 'src/policy/catalog_search_takeover.dart';
export 'src/preview/catalog_content_preview.dart';
export 'src/preview/content_preview_item.dart';
export 'src/preview/content_preview_layout.dart';
export 'src/preview/content_preview_menu.dart';
export 'src/preview/content_preview_op.dart';
export 'src/preview/content_preview_session.dart';
export 'src/scroll/page_scroll_reporter.dart';
export 'src/snapshot/catalog_snapshot_builder.dart';
export 'src/stickers/sticker_pack_strip.dart';
export 'src/stickers/stickers_page.dart';
export 'src/stickers/stickers_page_policy.dart';
export 'src/theme/chrome_catalog_theme.dart';
