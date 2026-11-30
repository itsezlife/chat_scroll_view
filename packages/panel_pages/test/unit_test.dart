/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:flutter_test/flutter_test.dart';

import 'atlas/glyph_atlas_host_test.dart' as glyph_atlas_host_test;
import 'atlas/glyph_plan_test.dart' as glyph_plan_test;
import 'bake/bake_activity_port_contract_test.dart'
    as bake_activity_port_contract_test;
import 'bake/catalog_bake_forwarder_test.dart' as catalog_bake_forwarder_test;
import 'bake/glyph_atlas_bake_port_test.dart' as glyph_atlas_bake_port_test;
import 'emoji/emoji_category_strip_test.dart' as emoji_category_strip_test;
import 'emoji/emoji_page_desktop_test.dart' as emoji_page_desktop_test;
import 'emoji/emoji_page_in_shell_test.dart' as emoji_page_in_shell_test;
import 'emoji/emoji_page_pointer_test.dart' as emoji_page_pointer_test;
import 'emoji/emoji_page_policy_test.dart' as emoji_page_policy_test;
import 'emoji/emoji_page_test.dart' as emoji_page_test;
import 'emoji/emoji_page_tooltip_test.dart' as emoji_page_tooltip_test;
import 'emoji/emoji_tab_icons_test.dart' as emoji_tab_icons_test;
import 'emoji/emoji_tone_picker_touch_test.dart'
    as emoji_tone_picker_touch_test;
import 'emoji/emoji_variant_picker_ink_test.dart'
    as emoji_variant_picker_ink_test;
import 'emoji/emoji_variant_picker_layout_test.dart'
    as emoji_variant_picker_layout_test;
import 'gifs/gif_page_search_test.dart' as gif_page_search_test;
import 'gifs/gif_page_test.dart' as gif_page_test;
import 'gifs/gif_row_layout_test.dart' as gif_row_layout_test;
import 'goldens/emoji_page_golden_test.dart' as emoji_page_golden_test;
import 'menu/catalog_context_menu_test.dart' as catalog_context_menu_test;
import 'menu/catalog_menu_icons_test.dart' as catalog_menu_icons_test;
import 'pack_sheet/emoji_pack_sheet_test.dart' as emoji_pack_sheet_test;
import 'pack_sheet/pack_sheet_action_test.dart' as pack_sheet_action_test;
import 'pack_sheet/pack_sheet_close_input_test.dart'
    as pack_sheet_close_input_test;
import 'pack_sheet/pack_sheet_drag_test.dart' as pack_sheet_drag_test;
import 'pack_sheet/pack_sheet_frame_test.dart' as pack_sheet_frame_test;
import 'pack_sheet/pack_sheet_route_test.dart' as pack_sheet_route_test;
import 'pack_sheet/sticker_pack_sheet_test.dart' as sticker_pack_sheet_test;
import 'page/catalog_page_contents_change_test.dart'
    as catalog_page_contents_change_test;
import 'page/catalog_page_in_shell_test.dart' as catalog_page_in_shell_test;
import 'page/catalog_page_model_test.dart' as catalog_page_model_test;
import 'page/catalog_page_sticky_test.dart' as catalog_page_sticky_test;
import 'page/catalog_page_test.dart' as catalog_page_test;
import 'page/catalog_sticky_header_test.dart' as catalog_sticky_header_test;
import 'policy/catalog_pointer_policy_test.dart' as catalog_pointer_policy_test;
import 'preview/content_preview_emoji_test.dart' as content_preview_emoji_test;
import 'preview/content_preview_gifs_test.dart' as content_preview_gifs_test;
import 'preview/content_preview_layout_test.dart'
    as content_preview_layout_test;
import 'preview/content_preview_menu_test.dart' as content_preview_menu_test;
import 'preview/content_preview_scrim_test.dart' as content_preview_scrim_test;
import 'preview/content_preview_stickers_test.dart'
    as content_preview_stickers_test;
import 'preview/preview_trace_test.dart' as preview_trace_test;
import 'scroll/page_scroll_reporter_test.dart' as page_scroll_reporter_test;
import 'snapshot/catalog_snapshot_builder_test.dart'
    as catalog_snapshot_builder_test;
import 'stickers/sticker_pack_strip_test.dart' as sticker_pack_strip_test;
import 'stickers/stickers_page_policy_test.dart' as stickers_page_policy_test;
import 'stickers/stickers_page_test.dart' as stickers_page_test;
import 'theme/chrome_catalog_theme_test.dart' as chrome_catalog_theme_test;

void main() {
  group('atlas/glyph_atlas_host_test.dart', glyph_atlas_host_test.main);
  group('atlas/glyph_plan_test.dart', glyph_plan_test.main);
  group(
    'bake/bake_activity_port_contract_test.dart',
    bake_activity_port_contract_test.main,
  );
  group(
    'bake/catalog_bake_forwarder_test.dart',
    catalog_bake_forwarder_test.main,
  );
  group(
    'bake/glyph_atlas_bake_port_test.dart',
    glyph_atlas_bake_port_test.main,
  );
  group('emoji/emoji_category_strip_test.dart', emoji_category_strip_test.main);
  group('emoji/emoji_page_desktop_test.dart', emoji_page_desktop_test.main);
  group('emoji/emoji_page_in_shell_test.dart', emoji_page_in_shell_test.main);
  group('emoji/emoji_page_pointer_test.dart', emoji_page_pointer_test.main);
  group('emoji/emoji_page_policy_test.dart', emoji_page_policy_test.main);
  group('emoji/emoji_page_test.dart', emoji_page_test.main);
  group('emoji/emoji_page_tooltip_test.dart', emoji_page_tooltip_test.main);
  group('emoji/emoji_tab_icons_test.dart', emoji_tab_icons_test.main);
  group(
    'emoji/emoji_tone_picker_touch_test.dart',
    emoji_tone_picker_touch_test.main,
  );
  group(
    'emoji/emoji_variant_picker_ink_test.dart',
    emoji_variant_picker_ink_test.main,
  );
  group(
    'emoji/emoji_variant_picker_layout_test.dart',
    emoji_variant_picker_layout_test.main,
  );
  group('gifs/gif_page_search_test.dart', gif_page_search_test.main);
  group('gifs/gif_page_test.dart', gif_page_test.main);
  group('gifs/gif_row_layout_test.dart', gif_row_layout_test.main);
  group('goldens/emoji_page_golden_test.dart', emoji_page_golden_test.main);
  group('menu/catalog_context_menu_test.dart', catalog_context_menu_test.main);
  group('menu/catalog_menu_icons_test.dart', catalog_menu_icons_test.main);
  group('pack_sheet/emoji_pack_sheet_test.dart', emoji_pack_sheet_test.main);
  group('pack_sheet/pack_sheet_action_test.dart', pack_sheet_action_test.main);
  group(
    'pack_sheet/pack_sheet_close_input_test.dart',
    pack_sheet_close_input_test.main,
  );
  group('pack_sheet/pack_sheet_drag_test.dart', pack_sheet_drag_test.main);
  group('pack_sheet/pack_sheet_frame_test.dart', pack_sheet_frame_test.main);
  group('pack_sheet/pack_sheet_route_test.dart', pack_sheet_route_test.main);
  group(
    'pack_sheet/sticker_pack_sheet_test.dart',
    sticker_pack_sheet_test.main,
  );
  group(
    'page/catalog_page_contents_change_test.dart',
    catalog_page_contents_change_test.main,
  );
  group(
    'page/catalog_page_in_shell_test.dart',
    catalog_page_in_shell_test.main,
  );
  group('page/catalog_page_model_test.dart', catalog_page_model_test.main);
  group('page/catalog_page_sticky_test.dart', catalog_page_sticky_test.main);
  group('page/catalog_page_test.dart', catalog_page_test.main);
  group(
    'page/catalog_sticky_header_test.dart',
    catalog_sticky_header_test.main,
  );
  group(
    'policy/catalog_pointer_policy_test.dart',
    catalog_pointer_policy_test.main,
  );
  group(
    'preview/content_preview_emoji_test.dart',
    content_preview_emoji_test.main,
  );
  group(
    'preview/content_preview_gifs_test.dart',
    content_preview_gifs_test.main,
  );
  group(
    'preview/content_preview_layout_test.dart',
    content_preview_layout_test.main,
  );
  group(
    'preview/content_preview_menu_test.dart',
    content_preview_menu_test.main,
  );
  group(
    'preview/content_preview_scrim_test.dart',
    content_preview_scrim_test.main,
  );
  group(
    'preview/content_preview_stickers_test.dart',
    content_preview_stickers_test.main,
  );
  group('preview/preview_trace_test.dart', preview_trace_test.main);
  group(
    'scroll/page_scroll_reporter_test.dart',
    page_scroll_reporter_test.main,
  );
  group(
    'snapshot/catalog_snapshot_builder_test.dart',
    catalog_snapshot_builder_test.main,
  );
  group('stickers/sticker_pack_strip_test.dart', sticker_pack_strip_test.main);
  group(
    'stickers/stickers_page_policy_test.dart',
    stickers_page_policy_test.main,
  );
  group('stickers/stickers_page_test.dart', stickers_page_test.main);
  group('theme/chrome_catalog_theme_test.dart', chrome_catalog_theme_test.main);
}
