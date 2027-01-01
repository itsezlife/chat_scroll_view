/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:flutter_test/flutter_test.dart';

import 'back/chat_back_ladder_test.dart' as back_chat_back_ladder_test;
import 'back/chat_back_policy_test.dart' as back_chat_back_policy_test;
import 'chat_list/chat_avatar_test.dart' as chat_list_chat_avatar_test;
import 'chat_list/chat_delete_dialog_test.dart'
    as chat_list_chat_delete_dialog_test;
import 'chat_list/chat_list_archive_help_test.dart'
    as chat_list_chat_list_archive_help_test;
import 'chat_list/chat_list_archive_test.dart'
    as chat_list_chat_list_archive_test;
import 'chat_list/chat_list_badge_strip_test.dart'
    as chat_list_chat_list_badge_strip_test;
import 'chat_list/chat_list_cell_layout_test.dart'
    as chat_list_chat_list_cell_layout_test;
import 'chat_list/chat_list_date_test.dart' as chat_list_chat_list_date_test;
import 'chat_list/chat_list_filter_tabs_test.dart'
    as chat_list_chat_list_filter_tabs_test;
import 'chat_list/chat_list_gestures_test.dart'
    as chat_list_chat_list_gestures_test;
import 'chat_list/chat_list_media_warmup_test.dart'
    as chat_list_chat_list_media_warmup_test;
import 'chat_list/chat_list_presence_row_test.dart'
    as chat_list_chat_list_presence_row_test;
import 'chat_list/chat_list_presence_test.dart'
    as chat_list_chat_list_presence_test;
import 'chat_list/chat_list_preview_line_test.dart'
    as chat_list_chat_list_preview_line_test;
import 'chat_list/chat_list_preview_test.dart'
    as chat_list_chat_list_preview_test;
import 'chat_list/chat_list_preview_text_test.dart'
    as chat_list_chat_list_preview_text_test;
import 'chat_list/chat_list_swipe_cell_test.dart'
    as chat_list_chat_list_swipe_cell_test;
import 'chat_list/chat_list_view_test.dart' as chat_list_chat_list_view_test;
import 'connection/connection_status_line_test.dart'
    as connection_connection_status_line_test;
import 'cue/chat_cues_test.dart' as cue_chat_cues_test;
import 'cue/chat_ui_cues_test.dart' as cue_chat_ui_cues_test;
import 'floating/floating_media_places_store_test.dart'
    as floating_floating_media_places_store_test;
import 'floating/floating_media_policy_test.dart'
    as floating_floating_media_policy_test;
import 'floating/floating_media_release_test.dart'
    as floating_floating_media_release_test;
import 'floating/floating_media_rest_test.dart'
    as floating_floating_media_rest_test;
import 'floating/round_float_handover_test.dart'
    as floating_round_float_handover_test;
import 'floating/round_float_table_test.dart'
    as floating_round_float_table_test;
import 'floating/skin/floating_media_areas_test.dart'
    as floating_skin_floating_media_areas_test;
import 'floating/skin/floating_media_drag_motion_test.dart'
    as floating_skin_floating_media_drag_motion_test;
import 'floating/skin/floating_media_passage_test.dart'
    as floating_skin_floating_media_passage_test;
import 'floating/skin/floating_round_test.dart'
    as floating_skin_floating_round_test;
import 'full_player/full_player_policy_test.dart'
    as full_player_full_player_policy_test;
import 'full_player/full_player_table_test.dart'
    as full_player_full_player_table_test;
import 'full_player/player_cast_test.dart' as player_cast_test;
import 'full_player/skin/full_player_controls_test.dart'
    as full_player_skin_full_player_controls_test;
import 'full_player/skin/full_player_frames_test.dart'
    as full_player_skin_full_player_frames_test;
import 'full_player/skin/full_player_looks_test.dart'
    as full_player_skin_full_player_looks_test;
import 'full_player/skin/full_player_panel_test.dart'
    as full_player_skin_full_player_panel_test;
import 'full_player/skin/full_player_sheet_test.dart'
    as full_player_skin_full_player_sheet_test;
import 'header/chat_header_controller_test.dart'
    as header_chat_header_controller_test;
import 'header/header_panel_inset_test.dart' as header_header_panel_inset_test;
import 'header/header_tap_guard_test.dart' as header_header_tap_guard_test;
import 'interaction/emoji_interaction_batcher_test.dart'
    as interaction_emoji_interaction_batcher_test;
import 'listeners/derived_value_test.dart' as derived_value_test;
import 'media_viewer/chat_media_gallery_test.dart'
    as media_viewer_chat_media_gallery_test;
import 'media_viewer/chat_media_origins_test.dart'
    as media_viewer_chat_media_origins_test;
import 'media_viewer/chat_media_viewer_open_test.dart'
    as media_viewer_chat_media_viewer_open_test;
import 'media_viewer/chat_media_viewer_surface_test.dart'
    as media_viewer_chat_media_viewer_surface_test;
import 'media_viewer/chat_viewer_chrome_test.dart'
    as media_viewer_chat_viewer_chrome_test;
import 'media_viewer/chat_viewer_icons_test.dart'
    as media_viewer_chat_viewer_icons_test;
import 'media_viewer/chat_viewer_menu_test.dart'
    as media_viewer_chat_viewer_menu_test;
import 'media_viewer/scanning_chat_media_history_test.dart'
    as media_viewer_scanning_chat_media_history_test;
import 'message_menu/message_menu_policy_test.dart' as message_menu_policy_test;
import 'notice/in_app_notice_test.dart' as notice_in_app_notice_test;
import 'open/chat_opening_area_test.dart' as open_chat_opening_area_test;
import 'open/chat_opening_controller_test.dart'
    as open_chat_opening_controller_test;
import 'open/chat_opening_policy_test.dart' as open_chat_opening_policy_test;
import 'open/chat_preview_test.dart' as open_chat_preview_test;
import 'open/chat_read_tracker_test.dart' as open_chat_read_tracker_test;
import 'open/chat_reading_position_test.dart'
    as open_chat_reading_position_test;
import 'open/held_open_policy_test.dart' as open_held_open_policy_test;
import 'open/held_open_test.dart' as open_held_open_test;
import 'open/unread_boundary_controller_test.dart'
    as open_unread_boundary_controller_test;
import 'page_down/page_down_controller_test.dart'
    as page_down_page_down_controller_test;
import 'page_down/page_down_read_policy_test.dart'
    as page_down_page_down_read_policy_test;
import 'playback/chat_history_queue_source_test.dart'
    as playback_chat_history_queue_source_test;
import 'playback/chat_item_playback_test.dart'
    as playback_chat_item_playback_test;
import 'playback/chat_list_queue_source_test.dart'
    as playback_chat_list_queue_source_test;
import 'playback/chat_listened_sink_test.dart'
    as playback_chat_listened_sink_test;
import 'playback/chat_playback_entry_test.dart'
    as playback_chat_playback_entry_test;
import 'playback/chat_playback_list_test.dart' as chat_playback_list_test;
import 'playback/chat_playback_store_test.dart'
    as playback_chat_playback_store_test;
import 'playback/chat_volume_key_start_test.dart'
    as playback_chat_volume_key_start_test;
import 'playback/playback_frames_test.dart' as playback_frames_test;
import 'player/player_bar_notice_test.dart' as player_player_bar_notice_test;
import 'player/player_bar_policy_test.dart' as player_player_bar_policy_test;
import 'player/player_bar_speed_test.dart' as player_player_bar_speed_test;
import 'player/player_bar_table_test.dart' as player_player_bar_table_test;
import 'player/player_bar_text_test.dart' as player_player_bar_text_test;
import 'player/skin/player_bar_controls_test.dart'
    as player_skin_player_bar_controls_test;
import 'player/skin/player_bar_frames_test.dart'
    as player_skin_player_bar_frames_test;
import 'player/skin/player_bar_geometry_test.dart'
    as player_skin_player_bar_geometry_test;
import 'player/skin/player_bar_line_test.dart'
    as player_skin_player_bar_line_test;
import 'player/skin/player_bar_looks_test.dart'
    as player_skin_player_bar_looks_test;
import 'player/skin/player_bar_order_test.dart'
    as player_skin_player_bar_order_test;
import 'player/skin/player_bar_panel_test.dart'
    as player_skin_player_bar_panel_test;
import 'player/skin/player_bar_press_test.dart'
    as player_skin_player_bar_press_test;
import 'player/skin/player_bar_speed_test.dart'
    as player_skin_player_bar_speed_test;
import 'player/skin/player_bar_swipe_test.dart'
    as player_skin_player_bar_swipe_test;
import 'player/skin/player_bar_text_view_test.dart'
    as player_skin_player_bar_text_view_test;
import 'player/skin/player_bar_volume_test.dart'
    as player_skin_player_bar_volume_test;
import 'presence/chat_status_subtitle_test.dart'
    as presence_chat_status_subtitle_test;
import 'presence/presence_golden_test.dart' as presence_presence_golden_test;
import 'presence/presence_strings_wording_test.dart'
    as presence_presence_strings_wording_test;
import 'presence/send_action_indicator_test.dart'
    as presence_send_action_indicator_test;
import 'raise/chat_raise_coordinator_test.dart'
    as raise_chat_raise_coordinator_test;
import 'raise/chat_raise_policy_test.dart' as raise_chat_raise_policy_test;
import 'reactions/chat_reactions_test.dart' as reactions_chat_reactions_test;
import 'reactions/quick_reaction_controller_test.dart'
    as reactions_quick_reaction_controller_test;
import 'reactions/quick_reaction_layer_test.dart'
    as reactions_quick_reaction_layer_test;
import 'reactions/reaction_activated_picture_test.dart'
    as reactions_reaction_activated_picture_test;
import 'reactions/reaction_chip_frame_test.dart'
    as reactions_reaction_chip_frame_test;
import 'reactions/reaction_chips_golden_test.dart'
    as reactions_reaction_chips_golden_test;
import 'reactions/reaction_chips_test.dart' as reactions_reaction_chips_test;
import 'reactions/reaction_chips_transition_test.dart'
    as reactions_reaction_chips_transition_test;
import 'reactions/reaction_flight_frame_test.dart'
    as reactions_reaction_flight_frame_test;
import 'reactions/reaction_flight_overlay_test.dart'
    as reactions_reaction_flight_overlay_test;
import 'reactions/reaction_flight_session_test.dart'
    as reactions_reaction_flight_session_test;
import 'reactions/reaction_landing_test.dart'
    as reactions_reaction_landing_test;
import 'reactions/reaction_menu_look_test.dart'
    as reactions_reaction_menu_look_test;
import 'reactions/reaction_people_throw_test.dart'
    as reactions_reaction_people_throw_test;
import 'reactions/reaction_picker_frame_test.dart'
    as reactions_reaction_picker_frame_test;
import 'reactions/reaction_picker_golden_test.dart'
    as reactions_reaction_picker_golden_test;
import 'reactions/reaction_picker_test.dart' as reactions_reaction_picker_test;
import 'reactions/reaction_strip_picture_test.dart'
    as reactions_reaction_strip_picture_test;
import 'reactions/reactors_controller_test.dart'
    as reactions_reactors_controller_test;
import 'reactions/reactors_golden_test.dart' as reactions_reactors_golden_test;
import 'reactions/reactors_menu_test.dart' as reactions_reactors_menu_test;
import 'reactions/reactors_popup_test.dart' as reactions_reactors_popup_test;
import 'reactions/unread_reactions_control_test.dart'
    as reactions_unread_reactions_control_test;
import 'reactions/unread_reactions_controller_test.dart'
    as reactions_unread_reactions_controller_test;
import 'reactions/unread_reactions_sight_test.dart'
    as reactions_unread_reactions_sight_test;
import 'record/chat_record_alert_test.dart' as record_chat_record_alert_test;
import 'record/chat_record_bar_test.dart' as record_chat_record_bar_test;
import 'record/chat_record_controller_test.dart'
    as record_chat_record_controller_test;
import 'record/chat_record_desk_test.dart' as record_chat_record_desk_test;
import 'record/chat_record_desktop_test.dart'
    as record_chat_record_desktop_test;
import 'record/chat_record_flight_test.dart' as record_chat_record_flight_test;
import 'record/chat_record_focus_policy_test.dart'
    as record_chat_record_focus_policy_test;
import 'record/chat_record_focus_test.dart' as record_chat_record_focus_test;
import 'record/chat_record_forms_test.dart' as record_chat_record_forms_test;
import 'record/chat_record_input_test.dart' as chat_record_input_test;
import 'record/chat_record_keys_test.dart' as record_chat_record_keys_test;
import 'record/chat_record_kind_hint_test.dart'
    as record_chat_record_kind_hint_test;
import 'record/chat_record_kind_menu_test.dart'
    as record_chat_record_kind_menu_test;
import 'record/chat_record_outside_test.dart'
    as record_chat_record_outside_test;
import 'record/chat_record_policy_test.dart' as record_chat_record_policy_test;
import 'record/chat_record_press_area_test.dart'
    as record_chat_record_press_area_test;
import 'record/chat_record_preview_test.dart'
    as record_chat_record_preview_test;
import 'record/chat_record_round_preview_test.dart'
    as record_chat_record_round_preview_test;
import 'record/chat_record_round_test.dart' as record_chat_record_round_test;
import 'record/chat_record_side_hint_test.dart'
    as record_chat_record_side_hint_test;
import 'record/chat_record_skin_test.dart' as record_chat_record_skin_test;
import 'record/chat_record_speech_test.dart' as record_chat_record_speech_test;
import 'record/chat_record_strip_wave_test.dart'
    as record_chat_record_strip_wave_test;
import 'record/chat_record_transcript_states_test.dart'
    as record_chat_record_transcript_states_test;
import 'record/chat_record_transcript_test.dart'
    as record_chat_record_transcript_test;
import 'record/record_field_motion_test.dart'
    as record_record_field_motion_test;
import 'record/record_flight_frame_test.dart'
    as record_record_flight_frame_test;
import 'record/record_frames_test.dart' as record_record_frames_test;
import 'record/record_live_text_test.dart' as record_record_live_text_test;
import 'record/record_live_wave_test.dart' as record_record_live_wave_test;
import 'record/record_preview_frames_test.dart'
    as record_record_preview_frames_test;
import 'record/record_preview_slot_test.dart' as record_preview_slot_test;
import 'record/record_round_frames_test.dart'
    as record_record_round_frames_test;
import 'record/record_speech_words_test.dart'
    as record_record_speech_words_test;
import 'record/record_strip_motion_test.dart'
    as record_record_strip_motion_test;
import 'record/record_transcript_test.dart' as record_record_transcript_test;
import 'record/record_trim_line_test.dart' as record_record_trim_line_test;
import 'record/record_wave_test.dart' as record_record_wave_test;
import 'sound_picker/skin/sound_picker_delete_test.dart'
    as sound_picker_skin_sound_picker_delete_test;
import 'sound_picker/skin/sound_picker_frames_test.dart'
    as sound_picker_skin_sound_picker_frames_test;
import 'sound_picker/skin/sound_picker_looks_test.dart'
    as sound_picker_skin_sound_picker_looks_test;
import 'sound_picker/skin/sound_picker_presenter_test.dart'
    as sound_picker_skin_sound_picker_presenter_test;
import 'sound_picker/skin/sound_picker_sections_test.dart'
    as sound_picker_skin_sound_picker_sections_test;
import 'sound_picker/skin/sound_picker_surface_test.dart'
    as sound_picker_skin_sound_picker_surface_test;
import 'sound_picker/skin/sound_picker_swipe_test.dart'
    as sound_picker_skin_sound_picker_swipe_test;
import 'sound_picker/skin/sound_picker_volume_test.dart'
    as sound_picker_skin_sound_picker_volume_test;
import 'sound_picker/sound_picker_actions_test.dart'
    as sound_picker_sound_picker_actions_test;
import 'sound_picker/sound_picker_controller_test.dart'
    as sound_picker_controller_test;
import 'sound_picker/sound_picker_policy_test.dart' as sound_picker_policy_test;
import 'sound_picker/sound_picker_scope_test.dart' as sound_picker_scope_test;
import 'sound_picker/tone_saver_test.dart' as sound_picker_tone_saver_test;
import 'transcription/clip_transcription_test.dart' as clip_transcription_test;
import 'transcription/transcription_route_policy_test.dart'
    as transcription_route_policy_test;
import 'view_once/media_deadlines_test.dart' as media_deadlines_test;
import 'view_once/skin/spent_media_row_test.dart' as spent_media_row_test;
import 'view_once/skin/view_once_motion_test.dart' as view_once_motion_test;
import 'view_once/skin/view_once_parts_test.dart' as view_once_parts_test;
import 'view_once/skin/view_once_picture_surface_test.dart'
    as view_once_picture_surface_test;
import 'view_once/skin/view_once_row_test.dart' as view_once_row_test;
import 'view_once/skin/view_once_surface_test.dart' as view_once_surface_test;
import 'view_once/view_once_controller_test.dart' as view_once_controller_test;
import 'view_once/view_once_device_test.dart' as view_once_device_test;
import 'view_once/view_once_hint_store_test.dart' as view_once_hint_store_test;
import 'view_once/view_once_picture_test.dart' as view_once_picture_test;
import 'view_once/view_once_playback_test.dart' as view_once_playback_test;
import 'view_once/view_once_policy_test.dart' as view_once_policy_test;
import 'view_once/view_once_timed_test.dart' as view_once_timed_test;

void main() {
  group('full_player/player_cast_test.dart', player_cast_test.main);
  group('listeners/derived_value_test.dart', derived_value_test.main);
  group(
    'playback/chat_volume_key_start_test.dart',
    playback_chat_volume_key_start_test.main,
  );
  group('playback/playback_frames_test.dart', playback_frames_test.main);
  group('playback/chat_playback_list_test.dart', chat_playback_list_test.main);
  group(
    'reactions/quick_reaction_controller_test.dart',
    reactions_quick_reaction_controller_test.main,
  );
  group(
    'reactions/quick_reaction_layer_test.dart',
    reactions_quick_reaction_layer_test.main,
  );
  group('chat_list_chat_avatar_test', chat_list_chat_avatar_test.main);
  group(
    'chat_list_chat_list_archive_help_test',
    chat_list_chat_list_archive_help_test.main,
  );
  group(
    'chat_list_chat_list_archive_test',
    chat_list_chat_list_archive_test.main,
  );
  group(
    'chat_list_chat_delete_dialog_test',
    chat_list_chat_delete_dialog_test.main,
  );
  group(
    'chat_list_chat_list_badge_strip_test',
    chat_list_chat_list_badge_strip_test.main,
  );
  group(
    'chat_list_chat_list_cell_layout_test',
    chat_list_chat_list_cell_layout_test.main,
  );
  group(
    'chat_list_chat_list_swipe_cell_test',
    chat_list_chat_list_swipe_cell_test.main,
  );
  group('chat_list_chat_list_date_test', chat_list_chat_list_date_test.main);
  group(
    'chat_list_chat_list_filter_tabs_test',
    chat_list_chat_list_filter_tabs_test.main,
  );
  group(
    'chat_list_chat_list_gestures_test',
    chat_list_chat_list_gestures_test.main,
  );
  group(
    'chat_list_chat_list_media_warmup_test',
    chat_list_chat_list_media_warmup_test.main,
  );
  group(
    'chat_list_chat_list_preview_test',
    chat_list_chat_list_preview_test.main,
  );
  group(
    'chat_list_chat_list_preview_line_test',
    chat_list_chat_list_preview_line_test.main,
  );
  group(
    'chat_list_chat_list_preview_text_test',
    chat_list_chat_list_preview_text_test.main,
  );
  group(
    'chat_list_chat_list_presence_row_test',
    chat_list_chat_list_presence_row_test.main,
  );
  group(
    'chat_list_chat_list_presence_test',
    chat_list_chat_list_presence_test.main,
  );
  group('chat_list_chat_list_view_test', chat_list_chat_list_view_test.main);
  group(
    'connection_connection_status_line_test',
    connection_connection_status_line_test.main,
  );
  group(
    'media_viewer_chat_media_gallery_test',
    media_viewer_chat_media_gallery_test.main,
  );
  group(
    'media_viewer_chat_media_origins_test',
    media_viewer_chat_media_origins_test.main,
  );
  group(
    'media_viewer_chat_media_viewer_open_test',
    media_viewer_chat_media_viewer_open_test.main,
  );
  group(
    'media_viewer_chat_media_viewer_surface_test',
    media_viewer_chat_media_viewer_surface_test.main,
  );
  group(
    'media_viewer_chat_viewer_chrome_test',
    media_viewer_chat_viewer_chrome_test.main,
  );
  group(
    'media_viewer_chat_viewer_icons_test',
    media_viewer_chat_viewer_icons_test.main,
  );
  group(
    'media_viewer_chat_viewer_menu_test',
    media_viewer_chat_viewer_menu_test.main,
  );
  group(
    'media_viewer_scanning_chat_media_history_test',
    media_viewer_scanning_chat_media_history_test.main,
  );
  group('notice_in_app_notice_test', notice_in_app_notice_test.main);
  group('open_held_open_policy_test', open_held_open_policy_test.main);
  group('open_chat_opening_area_test', open_chat_opening_area_test.main);
  group(
    'open_chat_opening_controller_test',
    open_chat_opening_controller_test.main,
  );
  group('open_chat_opening_policy_test', open_chat_opening_policy_test.main);
  group('open_chat_preview_test', open_chat_preview_test.main);
  group('open_held_open_test', open_held_open_test.main);
  group(
    'presence_chat_status_subtitle_test',
    presence_chat_status_subtitle_test.main,
  );
  group('presence_presence_golden_test', presence_presence_golden_test.main);
  group(
    'presence_presence_strings_wording_test',
    presence_presence_strings_wording_test.main,
  );
  group(
    'presence_send_action_indicator_test',
    presence_send_action_indicator_test.main,
  );
  group(
    'open_unread_boundary_controller_test',
    open_unread_boundary_controller_test.main,
  );
  group(
    'open_chat_reading_position_test',
    open_chat_reading_position_test.main,
  );
  group('open_chat_read_tracker_test', open_chat_read_tracker_test.main);
  group(
    'page_down_page_down_controller_test',
    page_down_page_down_controller_test.main,
  );
  group(
    'page_down_page_down_read_policy_test',
    page_down_page_down_read_policy_test.main,
  );
  group('back_chat_back_ladder_test', back_chat_back_ladder_test.main);
  group('back_chat_back_policy_test', back_chat_back_policy_test.main);
  group('cue/chat_cues_test.dart', cue_chat_cues_test.main);
  group('cue/chat_ui_cues_test.dart', cue_chat_ui_cues_test.main);
  group(
    'floating_floating_media_places_store_test',
    floating_floating_media_places_store_test.main,
  );
  group(
    'floating_floating_media_policy_test',
    floating_floating_media_policy_test.main,
  );
  group(
    'floating_floating_media_release_test',
    floating_floating_media_release_test.main,
  );
  group(
    'floating_floating_media_rest_test',
    floating_floating_media_rest_test.main,
  );
  group(
    'floating_round_float_handover_test',
    floating_round_float_handover_test.main,
  );
  group(
    'floating_round_float_table_test',
    floating_round_float_table_test.main,
  );
  group(
    'floating_skin_floating_media_areas_test',
    floating_skin_floating_media_areas_test.main,
  );
  group(
    'floating_skin_floating_media_drag_motion_test',
    floating_skin_floating_media_drag_motion_test.main,
  );
  group(
    'floating_skin_floating_media_passage_test',
    floating_skin_floating_media_passage_test.main,
  );
  group(
    'floating_skin_floating_round_test',
    floating_skin_floating_round_test.main,
  );
  group(
    'full_player_full_player_policy_test',
    full_player_full_player_policy_test.main,
  );
  group(
    'full_player_full_player_table_test',
    full_player_full_player_table_test.main,
  );
  group(
    'full_player_skin_full_player_controls_test',
    full_player_skin_full_player_controls_test.main,
  );
  group(
    'full_player_skin_full_player_frames_test',
    full_player_skin_full_player_frames_test.main,
  );
  group(
    'full_player_skin_full_player_looks_test',
    full_player_skin_full_player_looks_test.main,
  );
  group(
    'full_player_skin_full_player_panel_test',
    full_player_skin_full_player_panel_test.main,
  );
  group(
    'full_player_skin_full_player_sheet_test',
    full_player_skin_full_player_sheet_test.main,
  );
  group(
    'header_chat_header_controller_test',
    header_chat_header_controller_test.main,
  );
  group('header_header_panel_inset_test', header_header_panel_inset_test.main);
  group('header_header_tap_guard_test', header_header_tap_guard_test.main);
  group(
    'interaction_emoji_interaction_batcher_test',
    interaction_emoji_interaction_batcher_test.main,
  );
  group(
    'message_menu/message_menu_policy_test.dart',
    message_menu_policy_test.main,
  );
  group('record/chat_record_input_test.dart', chat_record_input_test.main);
  group('record/record_preview_slot_test.dart', record_preview_slot_test.main);
  group('clip_transcription_test', clip_transcription_test.main);
  group(
    'transcription_route_policy_test',
    transcription_route_policy_test.main,
  );
  group(
    'view_once/view_once_hint_store_test.dart',
    view_once_hint_store_test.main,
  );
  group(
    'reactions_reaction_chips_golden_test',
    reactions_reaction_chips_golden_test.main,
  );
  group(
    'reactions_reaction_flight_frame_test',
    reactions_reaction_flight_frame_test.main,
  );
  group(
    'reactions_reaction_flight_overlay_test',
    reactions_reaction_flight_overlay_test.main,
  );
  group(
    'reactions_reaction_flight_session_test',
    reactions_reaction_flight_session_test.main,
  );
  group(
    'reactions_reaction_landing_test',
    reactions_reaction_landing_test.main,
  );
  group(
    'raise/chat_raise_coordinator_test',
    raise_chat_raise_coordinator_test.main,
  );
  group('raise/chat_raise_policy_test', raise_chat_raise_policy_test.main);
  group('reactions_chat_reactions_test', reactions_chat_reactions_test.main);
  group(
    'reactions_reaction_activated_picture_test',
    reactions_reaction_activated_picture_test.main,
  );
  group(
    'reactions_reaction_chip_frame_test',
    reactions_reaction_chip_frame_test.main,
  );
  group('reactions_reaction_chips_test', reactions_reaction_chips_test.main);
  group(
    'reactions_reaction_chips_transition_test',
    reactions_reaction_chips_transition_test.main,
  );
  group(
    'reactions_reaction_picker_frame_test',
    reactions_reaction_picker_frame_test.main,
  );
  group(
    'reactions_reaction_picker_golden_test',
    reactions_reaction_picker_golden_test.main,
  );
  group('reactions_reaction_picker_test', reactions_reaction_picker_test.main);
  group(
    'reactions_reaction_strip_picture_test',
    reactions_reaction_strip_picture_test.main,
  );
  group(
    'reactions_reactors_controller_test',
    reactions_reactors_controller_test.main,
  );
  group('reactions_reactors_golden_test', reactions_reactors_golden_test.main);
  group('reactions_reactors_menu_test', reactions_reactors_menu_test.main);
  group('reactions_reactors_popup_test', reactions_reactors_popup_test.main);
  group(
    'reactions_reaction_menu_look_test',
    reactions_reaction_menu_look_test.main,
  );
  group(
    'reactions_reaction_people_throw_test',
    reactions_reaction_people_throw_test.main,
  );
  group(
    'reactions_unread_reactions_control_test',
    reactions_unread_reactions_control_test.main,
  );
  group(
    'reactions_unread_reactions_controller_test',
    reactions_unread_reactions_controller_test.main,
  );
  group(
    'reactions_unread_reactions_sight_test',
    reactions_unread_reactions_sight_test.main,
  );
  group(
    'record_chat_record_controller_test',
    record_chat_record_controller_test.main,
  );
  group('record_chat_record_desk_test', record_chat_record_desk_test.main);
  group(
    'record_chat_record_outside_test',
    record_chat_record_outside_test.main,
  );
  group('record_chat_record_policy_test', record_chat_record_policy_test.main);
  group(
    'record_chat_record_press_area_test',
    record_chat_record_press_area_test.main,
  );
  group('record_chat_record_skin_test', record_chat_record_skin_test.main);
  group('record_record_frames_test', record_record_frames_test.main);
  group('record_chat_record_round_test', record_chat_record_round_test.main);
  group(
    'record_chat_record_round_preview_test',
    record_chat_record_round_preview_test.main,
  );
  group(
    'record_chat_record_kind_hint_test',
    record_chat_record_kind_hint_test.main,
  );
  group('record_record_trim_line_test', record_record_trim_line_test.main);
  group(
    'record_record_round_frames_test',
    record_record_round_frames_test.main,
  );
  group('record_chat_record_alert_test', record_chat_record_alert_test.main);
  group(
    'record_chat_record_preview_test',
    record_chat_record_preview_test.main,
  );
  group(
    'record_chat_record_side_hint_test',
    record_chat_record_side_hint_test.main,
  );
  group(
    'record_record_preview_frames_test',
    record_record_preview_frames_test.main,
  );
  group(
    'record_record_strip_motion_test',
    record_record_strip_motion_test.main,
  );
  group(
    'record_chat_record_strip_wave_test',
    record_chat_record_strip_wave_test.main,
  );
  group('record_chat_record_flight_test', record_chat_record_flight_test.main);
  group(
    'record_chat_record_focus_policy_test',
    record_chat_record_focus_policy_test.main,
  );
  group('record_chat_record_focus_test', record_chat_record_focus_test.main);
  group(
    'record_record_flight_frame_test',
    record_record_flight_frame_test.main,
  );
  group('record_chat_record_bar_test', record_chat_record_bar_test.main);
  group(
    'record_chat_record_desktop_test',
    record_chat_record_desktop_test.main,
  );
  group('record_chat_record_forms_test', record_chat_record_forms_test.main);
  group('record_chat_record_keys_test', record_chat_record_keys_test.main);
  group(
    'record_chat_record_kind_menu_test',
    record_chat_record_kind_menu_test.main,
  );
  group('record_record_live_wave_test', record_record_live_wave_test.main);
  group('record_record_wave_test', record_record_wave_test.main);
  group(
    'playback_chat_history_queue_source_test',
    playback_chat_history_queue_source_test.main,
  );
  group(
    'playback_chat_item_playback_test',
    playback_chat_item_playback_test.main,
  );
  group(
    'playback_chat_list_queue_source_test',
    playback_chat_list_queue_source_test.main,
  );
  group(
    'playback_chat_listened_sink_test',
    playback_chat_listened_sink_test.main,
  );
  group(
    'playback_chat_playback_entry_test',
    playback_chat_playback_entry_test.main,
  );
  group(
    'playback_chat_playback_store_test',
    playback_chat_playback_store_test.main,
  );
  group('player_player_bar_notice_test', player_player_bar_notice_test.main);
  group('player_player_bar_policy_test', player_player_bar_policy_test.main);
  group('player_player_bar_speed_test', player_player_bar_speed_test.main);
  group('player_player_bar_table_test', player_player_bar_table_test.main);
  group('player_player_bar_text_test', player_player_bar_text_test.main);
  group(
    'player_skin_player_bar_controls_test',
    player_skin_player_bar_controls_test.main,
  );
  group(
    'player_skin_player_bar_frames_test',
    player_skin_player_bar_frames_test.main,
  );
  group(
    'player_skin_player_bar_geometry_test',
    player_skin_player_bar_geometry_test.main,
  );
  group(
    'player_skin_player_bar_line_test',
    player_skin_player_bar_line_test.main,
  );
  group(
    'player_skin_player_bar_looks_test',
    player_skin_player_bar_looks_test.main,
  );
  group(
    'player_skin_player_bar_order_test',
    player_skin_player_bar_order_test.main,
  );
  group(
    'player_skin_player_bar_panel_test',
    player_skin_player_bar_panel_test.main,
  );
  group(
    'player_skin_player_bar_press_test',
    player_skin_player_bar_press_test.main,
  );
  group(
    'player_skin_player_bar_speed_test',
    player_skin_player_bar_speed_test.main,
  );
  group(
    'player_skin_player_bar_swipe_test',
    player_skin_player_bar_swipe_test.main,
  );
  group(
    'player_skin_player_bar_text_view_test',
    player_skin_player_bar_text_view_test.main,
  );
  group(
    'player_skin_player_bar_volume_test',
    player_skin_player_bar_volume_test.main,
  );
  group(
    'sound_picker_skin_sound_picker_delete_test',
    sound_picker_skin_sound_picker_delete_test.main,
  );
  group(
    'sound_picker_skin_sound_picker_frames_test',
    sound_picker_skin_sound_picker_frames_test.main,
  );
  group(
    'sound_picker_skin_sound_picker_looks_test',
    sound_picker_skin_sound_picker_looks_test.main,
  );
  group(
    'sound_picker_skin_sound_picker_presenter_test',
    sound_picker_skin_sound_picker_presenter_test.main,
  );
  group(
    'sound_picker_skin_sound_picker_sections_test',
    sound_picker_skin_sound_picker_sections_test.main,
  );
  group(
    'sound_picker_skin_sound_picker_surface_test',
    sound_picker_skin_sound_picker_surface_test.main,
  );
  group(
    'sound_picker_skin_sound_picker_swipe_test',
    sound_picker_skin_sound_picker_swipe_test.main,
  );
  group(
    'sound_picker_skin_sound_picker_volume_test',
    sound_picker_skin_sound_picker_volume_test.main,
  );
  group(
    'sound_picker_sound_picker_actions_test',
    sound_picker_sound_picker_actions_test.main,
  );
  group('sound_picker_controller_test', sound_picker_controller_test.main);
  group('sound_picker_policy_test', sound_picker_policy_test.main);
  group('sound_picker_scope_test', sound_picker_scope_test.main);
  group('sound_picker_tone_saver_test', sound_picker_tone_saver_test.main);
  group('spent_media_row_test', spent_media_row_test.main);
  group('view_once_motion_test', view_once_motion_test.main);
  group('view_once_parts_test', view_once_parts_test.main);
  group('view_once_picture_surface_test', view_once_picture_surface_test.main);
  group('view_once_row_test', view_once_row_test.main);
  group('view_once_surface_test', view_once_surface_test.main);
  group('media_deadlines_test', media_deadlines_test.main);
  group('view_once_timed_test', view_once_timed_test.main);
  group('view_once_controller_test', view_once_controller_test.main);
  group('view_once_device_test', view_once_device_test.main);
  group('view_once_picture_test', view_once_picture_test.main);
  group('view_once_playback_test', view_once_playback_test.main);
  group('view_once_policy_test', view_once_policy_test.main);
  group(
    'record/chat_record_speech_test.dart',
    record_chat_record_speech_test.main,
  );
  group(
    'record/record_field_motion_test.dart',
    record_record_field_motion_test.main,
  );
  group('record/record_live_text_test.dart', record_record_live_text_test.main);
  group(
    'record/record_speech_words_test.dart',
    record_record_speech_words_test.main,
  );
  group(
    'record/record_transcript_test.dart',
    record_record_transcript_test.main,
  );
  group(
    'record/chat_record_transcript_states_test.dart',
    record_chat_record_transcript_states_test.main,
  );
  group(
    'record/chat_record_transcript_test.dart',
    record_chat_record_transcript_test.main,
  );
}
