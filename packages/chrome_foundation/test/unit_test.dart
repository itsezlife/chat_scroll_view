/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:flutter_test/flutter_test.dart';

import 'adaptive/chrome_input_class_test.dart' as chrome_input_class_test;
import 'adaptive/chrome_width_class_test.dart' as chrome_width_class_test;
import 'backdrop/backdrop_snapshot_test.dart' as backdrop_snapshot_test;
import 'backdrop/chrome_scrim_golden_test.dart' as chrome_scrim_golden_test;
import 'backdrop/chrome_scrim_preset_test.dart' as chrome_scrim_preset_test;
import 'backdrop/chrome_scrim_test.dart' as chrome_scrim_test;
import 'backdrop/stack_blur_test.dart' as stack_blur_test;
import 'box/chrome_alert_test.dart' as chrome_alert_test;
import 'box/chrome_box_layer_test.dart' as chrome_box_layer_test;
import 'box/chrome_box_test.dart' as chrome_box_test;
import 'box/chrome_tooltip_test.dart' as chrome_tooltip_test;
import 'button/chrome_buttons_test.dart' as chrome_buttons_test;
import 'counter/chrome_counter_badge_test.dart' as chrome_counter_badge_test;
import 'counter/chrome_counter_roll_test.dart' as chrome_counter_roll_test;
import 'cue/chrome_cue_table_test.dart' as chrome_cue_table_test;
import 'cue/chrome_cues_test.dart' as chrome_cues_test;
import 'glass/glass_flat_golden_test.dart' as glass_flat_golden_test;
import 'glass/glass_layer_watch_test.dart' as glass_layer_watch_test;
import 'glass/glass_material_test.dart' as glass_material_test;
import 'glass/glass_public_api_test.dart' as glass_public_api_test;
import 'glass/glass_shaders_test.dart' as glass_shaders_test;
import 'glass/glass_source_test.dart' as glass_source_test;
import 'glass/glass_strategy_test.dart' as glass_strategy_test;
import 'glass/glass_style_test.dart' as glass_style_test;
import 'glass/glass_surface_route_test.dart' as glass_surface_route_test;
import 'glass/glass_surface_test.dart' as glass_surface_test;
import 'header/header_panel_controller_test.dart'
    as header_panel_controller_test;
import 'header/header_panel_policy_test.dart' as header_panel_policy_test;
import 'header/header_panel_stack_test.dart' as header_panel_stack_test;
import 'icons/animated_chrome_icon_frames_test.dart'
    as animated_chrome_icon_frames_test;
import 'icons/chrome_icon_registry_test.dart' as chrome_icon_registry_test;
import 'icons/chrome_icon_test.dart' as chrome_icon_test;
import 'icons/chrome_morph_glyph_test.dart' as chrome_morph_glyph_test;
import 'icons/chrome_stroke_glyph_test.dart' as chrome_stroke_glyph_test;
import 'icons/lucide_font_test.dart' as lucide_font_test;
import 'keyboard/surface_keyboard_test.dart' as surface_keyboard_test;
import 'listenable/listenable_bridge_test.dart' as listenable_bridge_test;
import 'menu/chrome_back_claim_test.dart' as chrome_back_claim_test;
import 'menu/chrome_menu_body_test.dart' as chrome_menu_body_test;
import 'menu/chrome_menu_fit_test.dart' as chrome_menu_fit_test;
import 'menu/chrome_menu_gesture_test.dart' as chrome_menu_gesture_test;
import 'menu/chrome_menu_replace_test.dart' as chrome_menu_replace_test;
import 'menu/chrome_menu_rows_test.dart' as chrome_menu_rows_test;
import 'menu/chrome_menu_speed_slider_test.dart'
    as chrome_menu_speed_slider_test;
import 'menu/classic_menu_look_test.dart' as classic_menu_look_test;
import 'menu/classic_menu_palette_test.dart' as classic_menu_palette_test;
import 'menu/glass_menu_look_test.dart' as glass_menu_look_test;
import 'menu/overlay_back_button_listener_test.dart'
    as overlay_back_button_listener_test;
import 'menu/pointer_menu_aim_test.dart' as pointer_menu_aim_test;
import 'menu/pointer_menu_entry_test.dart' as pointer_menu_entry_test;
import 'menu/pointer_menu_golden_test.dart' as pointer_menu_golden_test;
import 'menu/pointer_menu_placement_test.dart' as pointer_menu_placement_test;
import 'menu/pointer_menu_reveal_test.dart' as pointer_menu_reveal_test;
import 'menu/pointer_menu_test.dart' as pointer_menu_test;
import 'motion/appear_motion_test.dart' as appear_motion_test;
import 'motion/bulletin_motion_test.dart' as bulletin_motion_test;
import 'motion/chrome_archive_timing_test.dart' as chrome_archive_timing_test;
import 'motion/chrome_header_timing_test.dart' as chrome_header_timing_test;
import 'motion/chrome_ink_scale_test.dart' as chrome_ink_scale_test;
import 'motion/chrome_ink_test.dart' as chrome_ink_test;
import 'motion/chrome_ink_yield_test.dart' as chrome_ink_yield_test;
import 'motion/chrome_motion_scope_test.dart' as chrome_motion_scope_test;
import 'motion/chrome_motion_speed_test.dart' as chrome_motion_speed_test;
import 'motion/chrome_motion_test.dart' as chrome_motion_test;
import 'motion/chrome_source_spring_timing_test.dart'
    as chrome_source_spring_timing_test;
import 'motion/chrome_swipe_timing_test.dart' as chrome_swipe_timing_test;
import 'motion/no_literal_durations_test.dart' as no_literal_durations_test;
import 'motion/overshoot_curve_test.dart' as overshoot_curve_test;
import 'motion/pointer_menu_motion_test.dart' as pointer_menu_motion_test;
import 'motion/scale_pressable_test.dart' as scale_pressable_test;
import 'motion/selection_menu_motion_test.dart' as selection_menu_motion_test;
import 'motion/spoiler_motion_test.dart' as spoiler_motion_test;
import 'palette/chrome_contrast_test.dart' as chrome_contrast_test;
import 'palette/chrome_palette_test.dart' as chrome_palette_test;
import 'palette/palette_contrast_test.dart' as palette_contrast_test;
import 'palette/palette_swatch_golden_test.dart' as palette_swatch_golden_test;
import 'peek/peek_card_frame_test.dart' as peek_card_frame_test;
import 'peek/peek_card_layout_test.dart' as peek_card_layout_test;
import 'peek/peek_policy_test.dart' as peek_policy_test;
import 'peek/peek_session_test.dart' as peek_session_test;
import 'sheet/chrome_sheet_close_input_test.dart'
    as chrome_sheet_close_input_test;
import 'sheet/chrome_sheet_drag_test.dart' as chrome_sheet_drag_test;
import 'sheet/chrome_sheet_pull_test.dart' as chrome_sheet_pull_test;
import 'sheet/chrome_sheet_test.dart' as chrome_sheet_test;
import 'spoiler/media_spoiler_veil_test.dart' as media_spoiler_veil_test;
import 'strings/chrome_strings_presets_test.dart'
    as chrome_strings_presets_test;
import 'strings/chrome_strings_scope_test.dart' as chrome_strings_scope_test;
import 'surface/chrome_header_shadow_test.dart' as chrome_header_shadow_test;
import 'surface/chrome_surface_test.dart' as chrome_surface_test;
import 'text/chrome_number_text_test.dart' as chrome_number_text_test;
import 'text/chrome_rolling_text_test.dart' as chrome_rolling_text_test;
import 'theme/chrome_monospace_test.dart' as chrome_monospace_test;
import 'theme/chrome_theme_data_test.dart' as chrome_theme_data_test;
import 'theme/chrome_theme_scope_test.dart' as chrome_theme_scope_test;
import 'theme/chrome_typography_test.dart' as chrome_typography_test;
import 'tokens/action_tokens_test.dart' as action_tokens_test;
import 'tokens/attach_tokens_test.dart' as attach_tokens_test;
import 'tokens/bulletin_tokens_test.dart' as bulletin_tokens_test;
import 'tokens/chat_list_tokens_test.dart' as chat_list_tokens_test;
import 'tokens/composer_tokens_test.dart' as composer_tokens_test;
import 'tokens/full_player_tokens_test.dart' as full_player_tokens_test;
import 'tokens/glass_material_tokens_test.dart' as glass_material_tokens_test;
import 'tokens/panel_tokens_test.dart' as panel_tokens_test;
import 'tokens/placeholder_tokens_test.dart' as placeholder_tokens_test;
import 'tokens/player_bar_tokens_test.dart' as player_bar_tokens_test;
import 'tokens/pointer_menu_tokens_test.dart' as pointer_menu_tokens_test;
import 'tokens/reaction_chip_tokens_test.dart' as reaction_chip_tokens_test;
import 'tokens/record_tokens_test.dart' as record_tokens_test;
import 'tokens/selection_menu_tokens_test.dart' as selection_menu_tokens_test;
import 'tokens/spoiler_tokens_test.dart' as spoiler_tokens_test;

void main() {
  group('adaptive/chrome_input_class_test.dart', chrome_input_class_test.main);
  group('adaptive/chrome_width_class_test.dart', chrome_width_class_test.main);
  group('backdrop/backdrop_snapshot_test.dart', backdrop_snapshot_test.main);
  group(
    'backdrop/chrome_scrim_golden_test.dart',
    chrome_scrim_golden_test.main,
  );
  group(
    'backdrop/chrome_scrim_preset_test.dart',
    chrome_scrim_preset_test.main,
  );
  group('backdrop/chrome_scrim_test.dart', chrome_scrim_test.main);
  group('backdrop/stack_blur_test.dart', stack_blur_test.main);
  group('box/chrome_alert_test.dart', chrome_alert_test.main);
  group('box/chrome_box_layer_test.dart', chrome_box_layer_test.main);
  group('box/chrome_box_test.dart', chrome_box_test.main);
  group('box/chrome_tooltip_test.dart', chrome_tooltip_test.main);
  group('button/chrome_buttons_test.dart', chrome_buttons_test.main);
  group(
    'counter/chrome_counter_badge_test.dart',
    chrome_counter_badge_test.main,
  );
  group('counter/chrome_counter_roll_test.dart', chrome_counter_roll_test.main);
  group('cue/chrome_cue_table_test.dart', chrome_cue_table_test.main);
  group('cue/chrome_cues_test.dart', chrome_cues_test.main);
  group('glass/glass_flat_golden_test.dart', glass_flat_golden_test.main);
  group('glass/glass_public_api_test.dart', glass_public_api_test.main);
  group('glass/glass_shaders_test.dart', glass_shaders_test.main);
  group('glass/glass_layer_watch_test.dart', glass_layer_watch_test.main);
  group('glass/glass_source_test.dart', glass_source_test.main);
  group('glass/glass_strategy_test.dart', glass_strategy_test.main);
  group('glass/glass_style_test.dart', glass_style_test.main);
  group('glass/glass_surface_route_test.dart', glass_surface_route_test.main);
  group('glass/glass_material_test.dart', glass_material_test.main);
  group('glass/glass_surface_test.dart', glass_surface_test.main);
  group(
    'header/header_panel_controller_test.dart',
    header_panel_controller_test.main,
  );
  group('header/header_panel_policy_test.dart', header_panel_policy_test.main);
  group('header/header_panel_stack_test.dart', header_panel_stack_test.main);
  group(
    'icons/animated_chrome_icon_frames_test.dart',
    animated_chrome_icon_frames_test.main,
  );
  group('icons/chrome_icon_registry_test.dart', chrome_icon_registry_test.main);
  group('icons/chrome_icon_test.dart', chrome_icon_test.main);
  group('icons/chrome_morph_glyph_test.dart', chrome_morph_glyph_test.main);
  group('icons/chrome_stroke_glyph_test.dart', chrome_stroke_glyph_test.main);
  group('icons/lucide_font_test.dart', lucide_font_test.main);
  group('keyboard/surface_keyboard_test.dart', surface_keyboard_test.main);
  group('listenable/listenable_bridge_test.dart', listenable_bridge_test.main);
  group('menu/classic_menu_look_test.dart', classic_menu_look_test.main);
  group('menu/classic_menu_palette_test.dart', classic_menu_palette_test.main);
  group('menu/chrome_menu_body_test.dart', chrome_menu_body_test.main);
  group('menu/chrome_menu_fit_test.dart', chrome_menu_fit_test.main);
  group('menu/chrome_menu_gesture_test.dart', chrome_menu_gesture_test.main);
  group('menu/chrome_back_claim_test.dart', chrome_back_claim_test.main);
  group('menu/chrome_menu_replace_test.dart', chrome_menu_replace_test.main);
  group('menu/chrome_menu_rows_test.dart', chrome_menu_rows_test.main);
  group(
    'menu/chrome_menu_speed_slider_test.dart',
    chrome_menu_speed_slider_test.main,
  );
  group('menu/glass_menu_look_test.dart', glass_menu_look_test.main);
  group(
    'menu/overlay_back_button_listener_test.dart',
    overlay_back_button_listener_test.main,
  );
  group('menu/pointer_menu_aim_test.dart', pointer_menu_aim_test.main);
  group('menu/pointer_menu_test.dart', pointer_menu_test.main);
  group('menu/pointer_menu_golden_test.dart', pointer_menu_golden_test.main);
  group('menu/pointer_menu_entry_test.dart', pointer_menu_entry_test.main);
  group(
    'menu/pointer_menu_placement_test.dart',
    pointer_menu_placement_test.main,
  );
  group('menu/pointer_menu_reveal_test.dart', pointer_menu_reveal_test.main);
  group('motion/appear_motion_test.dart', appear_motion_test.main);
  group(
    'motion/chrome_archive_timing_test.dart',
    chrome_archive_timing_test.main,
  );
  group(
    'motion/chrome_header_timing_test.dart',
    chrome_header_timing_test.main,
  );
  group('motion/bulletin_motion_test.dart', bulletin_motion_test.main);
  group('motion/chrome_ink_scale_test.dart', chrome_ink_scale_test.main);
  group('motion/chrome_ink_test.dart', chrome_ink_test.main);
  group('motion/chrome_ink_yield_test.dart', chrome_ink_yield_test.main);
  group('motion/chrome_motion_scope_test.dart', chrome_motion_scope_test.main);
  group('motion/chrome_motion_speed_test.dart', chrome_motion_speed_test.main);
  group('motion/chrome_motion_test.dart', chrome_motion_test.main);
  group(
    'motion/chrome_source_spring_timing_test.dart',
    chrome_source_spring_timing_test.main,
  );
  group('motion/chrome_swipe_timing_test.dart', chrome_swipe_timing_test.main);
  group(
    'motion/no_literal_durations_test.dart',
    no_literal_durations_test.main,
  );
  group('motion/overshoot_curve_test.dart', overshoot_curve_test.main);
  group('motion/pointer_menu_motion_test.dart', pointer_menu_motion_test.main);
  group('motion/scale_pressable_test.dart', scale_pressable_test.main);
  group(
    'motion/selection_menu_motion_test.dart',
    selection_menu_motion_test.main,
  );
  group('motion/spoiler_motion_test.dart', spoiler_motion_test.main);
  group('palette/chrome_contrast_test.dart', chrome_contrast_test.main);
  group('palette/chrome_palette_test.dart', chrome_palette_test.main);
  group('palette/palette_contrast_test.dart', palette_contrast_test.main);
  group(
    'palette/palette_swatch_golden_test.dart',
    palette_swatch_golden_test.main,
  );
  group('peek/peek_card_frame_test.dart', peek_card_frame_test.main);
  group('peek/peek_card_layout_test.dart', peek_card_layout_test.main);
  group('peek/peek_policy_test.dart', peek_policy_test.main);
  group('peek/peek_session_test.dart', peek_session_test.main);
  group(
    'sheet/chrome_sheet_close_input_test.dart',
    chrome_sheet_close_input_test.main,
  );
  group('sheet/chrome_sheet_drag_test.dart', chrome_sheet_drag_test.main);
  group('sheet/chrome_sheet_pull_test.dart', chrome_sheet_pull_test.main);
  group('sheet/chrome_sheet_test.dart', chrome_sheet_test.main);
  group(
    'surface/chrome_header_shadow_test.dart',
    chrome_header_shadow_test.main,
  );
  group('surface/chrome_surface_test.dart', chrome_surface_test.main);
  group('text/chrome_number_text_test.dart', chrome_number_text_test.main);
  group('text/chrome_rolling_text_test.dart', chrome_rolling_text_test.main);
  group('spoiler/media_spoiler_veil_test.dart', media_spoiler_veil_test.main);
  group(
    'strings/chrome_strings_presets_test.dart',
    chrome_strings_presets_test.main,
  );
  group(
    'strings/chrome_strings_scope_test.dart',
    chrome_strings_scope_test.main,
  );
  group('theme/chrome_monospace_test.dart', chrome_monospace_test.main);
  group('theme/chrome_theme_data_test.dart', chrome_theme_data_test.main);
  group('theme/chrome_theme_scope_test.dart', chrome_theme_scope_test.main);
  group('theme/chrome_typography_test.dart', chrome_typography_test.main);
  group('tokens/action_tokens_test.dart', action_tokens_test.main);
  group('tokens/attach_tokens_test.dart', attach_tokens_test.main);
  group('tokens/chat_list_tokens_test.dart', chat_list_tokens_test.main);
  group('tokens/bulletin_tokens_test.dart', bulletin_tokens_test.main);
  group('tokens/composer_tokens_test.dart', composer_tokens_test.main);
  group('tokens/full_player_tokens_test.dart', full_player_tokens_test.main);
  group(
    'tokens/glass_material_tokens_test.dart',
    glass_material_tokens_test.main,
  );
  group('tokens/panel_tokens_test.dart', panel_tokens_test.main);
  group('tokens/pointer_menu_tokens_test.dart', pointer_menu_tokens_test.main);
  group('tokens/placeholder_tokens_test.dart', placeholder_tokens_test.main);
  group(
    'tokens/selection_menu_tokens_test.dart',
    selection_menu_tokens_test.main,
  );
  group(
    'tokens/reaction_chip_tokens_test.dart',
    reaction_chip_tokens_test.main,
  );
  group('tokens/player_bar_tokens_test.dart', player_bar_tokens_test.main);
  group('tokens/record_tokens_test.dart', record_tokens_test.main);
  group('tokens/spoiler_tokens_test.dart', spoiler_tokens_test.main);
}
