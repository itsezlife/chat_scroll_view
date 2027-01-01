/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:flutter_test/flutter_test.dart';

import 'backend/account_chats_test.dart' as account_chats_test;
import 'backend/account_commands_test.dart' as account_commands_test;
import 'backend/account_library_test.dart' as account_library_test;
import 'backend/account_messages_test.dart' as account_messages_test;
import 'backend/account_reactions_test.dart' as account_reactions_test;
import 'backend/backend_imports_test.dart' as backend_imports_test;
import 'backend/backend_test.dart' as backend_test;
import 'backend/chat_history_remote_test.dart' as chat_history_remote_test;
import 'backend/fake/chat_server_link_test.dart' as chat_server_link_test;
import 'backend/fake/chat_server_move_test.dart' as chat_server_move_test;
import 'backend/fake/chat_server_requests_test.dart'
    as chat_server_requests_test;
import 'backend/fake/chat_server_seed_test.dart' as chat_server_seed_test;
import 'backend/fake/chat_server_test.dart' as chat_server_test;
import 'backend/fake/fixtures/animated_emoji_pack_test.dart'
    as animated_emoji_pack_test;
import 'backend/fake/fixtures/bundled_account_test.dart'
    as bundled_account_test;
import 'backend/fake/fixtures/bundled_packs_test.dart' as bundled_packs_test;
import 'backend/fake/fixtures/chat_data_source_bodies_test.dart'
    as chat_data_source_bodies_test;
import 'backend/fake/fixtures/lottie_sticker_pack_test.dart'
    as lottie_sticker_pack_test;
import 'backend/fake/fixtures/seed_audio_messages_test.dart'
    as seed_audio_messages_test;
import 'backend/fake/fixtures/static_sticker_pack_test.dart'
    as static_sticker_pack_test;
import 'backend/fake/fixtures/video_sticker_pack_test.dart'
    as video_sticker_pack_test;
import 'backend/fake/history_changes_test.dart' as history_changes_test;
import 'backend/fake/longer_history_test.dart' as longer_history_test;
import 'backend/fake/presence_source_test.dart' as presence_source_test;
import 'backend/fake/reaction_peers_test.dart' as reaction_peers_test;
import 'backend/fake/reactors_source_test.dart' as reactors_source_test;
import 'backend/fake/sync_source_state_test.dart' as sync_source_state_test;
import 'backend/fake/sync_source_test.dart' as sync_source_test;
import 'backend/fake/upload_transport_test.dart' as upload_transport_test;
import 'backend/feed/account_without_a_log_test.dart'
    as account_without_a_log_test;
import 'backend/feed/sync_source_feed_test.dart' as sync_source_feed_test;
import 'backend/mention_directory_test.dart' as mention_directory_test;
import 'backend/opened_content_server_test.dart' as opened_content_server_test;
import 'backend/supabase/account_library_supabase_test.dart'
    as account_library_supabase_test;
import 'backend/supabase/backend_adapter_test.dart' as backend_adapter_test;
import 'backend/supabase/backend_client_test.dart' as backend_client_test;
import 'backend/supabase/backend_library_adapter_test.dart'
    as backend_library_adapter_test;
import 'backend/supabase/backend_message_cache_test.dart'
    as backend_message_cache_test;
import 'backend/supabase/backend_reactions_test.dart' as backend_reactions_test;
import 'backend/supabase/backend_request_adapter_test.dart'
    as backend_request_adapter_test;
import 'backend/supabase/backend_transport_observed_test.dart'
    as backend_transport_observed_test;
import 'backend/supabase/backend_transport_supabase_test.dart'
    as backend_transport_supabase_test;
import 'backend/supabase/chat_history_remote_supabase_test.dart'
    as chat_history_remote_supabase_test;
import 'backend/supabase/dto/backend_error_dto_test.dart'
    as backend_error_dto_test;
import 'backend/supabase/dto/backend_library_dto_test.dart'
    as backend_library_dto_test;
import 'backend/supabase/dto/backend_message_dto_test.dart'
    as backend_message_dto_test;
import 'backend/supabase/dto/backend_presence_dto_test.dart'
    as backend_presence_dto_test;
import 'backend/supabase/dto/backend_settings_dto_test.dart'
    as backend_settings_dto_test;
import 'backend/supabase/dto/backend_sync_dto_test.dart'
    as backend_sync_dto_test;
import 'backend/supabase/legacy_senders_test.dart' as legacy_senders_test;
import 'backend/supabase/library_seed_test.dart' as library_seed_test;
import 'backend/supabase/notify_settings_server_supabase_test.dart'
    as notify_settings_server_supabase_test;
import 'backend/supabase/presence_source_supabase_test.dart'
    as presence_source_supabase_test;
import 'backend/supabase/sync_source_supabase_test.dart'
    as sync_source_supabase_test;
import 'chat_perf/churn_test.dart' as chat_perf_churn_test;
import 'chat_perf/corpus_test.dart' as chat_perf_corpus_test;
import 'chat_perf/ime_scenarios_test.dart' as chat_perf_ime_scenarios_test;
import 'chat_perf/keyboard_ramp_test.dart' as chat_perf_keyboard_ramp_test;
import 'chat_perf/keyboard_scenarios_test.dart'
    as chat_perf_keyboard_scenarios_test;
import 'chat_perf/metrics_test.dart' as chat_perf_metrics_test;
import 'chat_perf/registry_test.dart' as chat_perf_registry_test;
import 'chat_perf/report_document_test.dart' as chat_perf_report_document_test;
import 'chat_perf/runner_fingerprint_test.dart'
    as chat_perf_runner_fingerprint_test;
import 'chat_perf/runner_gates_test.dart' as chat_perf_runner_gates_test;
import 'chat_perf/runner_lock_retry_test.dart'
    as chat_perf_runner_lock_retry_test;
import 'chat_perf/runner_verdict_test.dart' as chat_perf_runner_verdict_test;
import 'chat_perf/scale_test.dart' as chat_perf_scale_test;
import 'chat_perf/scenario_index_test.dart' as chat_perf_scenario_index_test;
import 'chat_perf/scroll_scenarios_test.dart'
    as chat_perf_scroll_scenarios_test;
import 'chat_perf/selection_scenarios_test.dart'
    as chat_perf_selection_scenarios_test;
import 'chat_perf/semantics_test.dart' as chat_perf_semantics_test;
import 'chat_perf/table_test.dart' as chat_perf_table_test;
import 'chat_perf/trace_counts_test.dart' as chat_perf_trace_counts_test;
import 'common/config/app_config_test.dart' as app_config_test;
import 'common/content/app_reaction_set_test.dart' as app_reaction_set_test;
import 'common/content/packed_path_test.dart' as packed_path_test;
import 'common/l10n/app_language_test.dart' as app_language_test;
import 'common/l10n/arb_keys_test.dart' as arb_keys_test;
import 'common/l10n/chrome_strings_l10n_test.dart' as chrome_strings_l10n_test;
import 'common/l10n/no_text_literals_test.dart' as no_text_literals_test;
import 'common/model/chat_body_markdown_test.dart' as chat_body_markdown_test;
import 'common/model/chat_bulletins_test.dart' as chat_bulletins_test;
import 'common/model/chat_id_test.dart' as chat_id_test;
import 'common/model/chat_kind_test.dart' as chat_kind_test;
import 'common/model/chat_message_markdown_test.dart'
    as chat_message_markdown_test;
import 'common/model/chat_message_preview_test.dart'
    as chat_message_preview_test;
import 'common/model/chat_open_window_test.dart' as chat_open_window_test;
import 'common/model/chat_rights_test.dart' as chat_rights_test;
import 'common/model/message_edit_item_test.dart' as message_edit_item_test;
import 'common/model/outgoing_payload_test.dart' as outgoing_payload_test;
import 'common/model/sticker_message_body_test.dart'
    as sticker_message_body_test;
import 'common/platform/cache_directory_test.dart' as cache_directory_test;
import 'common/platform/screen_light_test.dart' as screen_light_test;
import 'common/platform/secure_window_test.dart' as secure_window_test;
import 'common/router/app_navigator_test.dart' as app_navigator_test;
import 'common/router/app_page_route_test.dart' as app_page_route_test;
import 'common/router/app_sheet_test.dart' as app_sheet_test;
import 'common/router/app_surface_keyboard_test.dart'
    as app_surface_keyboard_test;
import 'common/storage/chat_facts_codec_test.dart' as chat_facts_codec_test;
import 'common/storage/chat_message_cache_codec_test.dart'
    as chat_message_cache_codec_test;
import 'common/storage/chat_records_test.dart' as chat_records_test;
import 'common/storage/chat_rights_codec_test.dart' as chat_rights_codec_test;
import 'common/storage/database_test.dart' as database_test;
import 'common/storage/drift_web_assets_test.dart' as drift_web_assets_test;
import 'common/storage/notify_settings_codec_test.dart'
    as notify_settings_codec_test;
import 'common/storage/stored_setting_test.dart' as stored_setting_test;
import 'common/theme/app_theme_test.dart' as app_theme_test;
import 'common/theme/colour_literals_test.dart' as colour_literals_test;
import 'common/util/mapped_value_listenable_test.dart'
    as mapped_value_listenable_test;
import 'common/util/server_return_watch_test.dart' as server_return_watch_test;
import 'common/util/soft_keyboard_extent_test.dart'
    as soft_keyboard_extent_test;
import 'common/widget/app_text_button_test.dart' as app_text_button_test;
import 'drift/app/migration_test.dart' as migration_test;
import 'feature/account/controller/account_chat_facts_test.dart'
    as account_chat_facts_test;
import 'feature/account/controller/account_chat_rights_test.dart'
    as account_chat_rights_test;
import 'feature/account/controller/account_connection_test.dart'
    as connection_status_test;
import 'feature/account/controller/backend_account_sync_test.dart'
    as backend_account_sync_test;
import 'feature/account/data/account_drafts_test.dart' as account_drafts_test;
import 'feature/app/controller/chat_open_router_test.dart'
    as chat_open_router_test;
import 'feature/app/controller/frame_rate_boost_test.dart'
    as frame_rate_boost_test;
import 'feature/app/controller/overlay_pause_observer_test.dart'
    as overlay_pause_observer_test;
import 'feature/app/controller/pre_ime_back_native_test.dart'
    as pre_ime_back_native_test;
import 'feature/app/data/app_stores_test.dart' as app_stores_test;
import 'feature/app/model/app_platform_policy_test.dart'
    as app_platform_policy_test;
import 'feature/app/widget/app_chrome_text_test.dart' as app_chrome_text_test;
import 'feature/app/widget/app_language_switch_test.dart'
    as app_language_switch_test;
import 'feature/app/widget/app_media_loading_style_test.dart'
    as app_media_loading_style_test;
import 'feature/app/widget/app_without_lab_test.dart' as app_without_lab_test;
import 'feature/app/widget/chat_width_theme_test.dart' as chat_width_theme_test;
import 'feature/app/widget/feedback_surface_test.dart' as feedback_surface_test;
import 'feature/app/widget/glyph_warmup_test.dart' as glyph_warmup_test;
import 'feature/app/widget/mouse_back_button_test.dart'
    as mouse_back_button_test;
import 'feature/audio/controller/app_audio_test.dart' as app_audio_test;
import 'feature/audio/controller/app_playback_test.dart' as app_playback_test;
import 'feature/audio/controller/app_transcription_test.dart'
    as app_transcription_test;
import 'feature/audio/controller/notice_sounds_test.dart' as notice_sounds_test;
import 'feature/audio/controller/recording_speech_test.dart'
    as recording_speech_test;
import 'feature/audio/data/audio_composition_test.dart'
    as audio_composition_test;
import 'feature/audio/data/chrome_cue_sink_samples_test.dart'
    as chrome_cue_sink_samples_test;
import 'feature/audio/data/clip_recogniser_deepgram_test.dart'
    as clip_recogniser_deepgram_test;
import 'feature/audio/data/cue_settings_test.dart' as cue_settings_test;
import 'feature/audio/data/hint_counts_test.dart' as hint_counts_test;
import 'feature/audio/data/kept_transcripts_test.dart' as kept_transcripts_test;
import 'feature/audio/data/last_round_camera_test.dart'
    as last_round_camera_test;
import 'feature/audio/data/message_sound_bytes_test.dart'
    as message_sound_bytes_test;
import 'feature/audio/data/message_sound_files_test.dart'
    as message_sound_files_test;
import 'feature/audio/data/notice_previews_test.dart' as notice_previews_test;
import 'feature/audio/data/opened_content_report_test.dart'
    as opened_content_report_test;
import 'feature/audio/data/outgoing_recording_test.dart'
    as outgoing_recording_test;
import 'feature/audio/data/page_recordings_test.dart' as page_recordings_test;
import 'feature/audio/data/playback_composition_test.dart'
    as playback_composition_test;
import 'feature/audio/data/player_backend_on_demand_test.dart'
    as player_backend_on_demand_test;
import 'feature/audio/data/record_takes_test.dart' as record_takes_test;
import 'feature/audio/data/sound_ports_test.dart' as sound_ports_test;
import 'feature/audio/data/spent_content_test.dart' as spent_content_test;
import 'feature/audio/data/tone_catalog_device_test.dart'
    as tone_catalog_device_test;
import 'feature/audio/data/tone_length_test.dart' as tone_length_test;
import 'feature/audio/data/tone_picking_test.dart' as tone_picking_test;
import 'feature/audio/data/view_once_device_platform_test.dart'
    as view_once_device_platform_test;
import 'feature/audio/data/voice_needs_whole_test.dart'
    as voice_needs_whole_test;
import 'feature/audio/model/chat_moments_test.dart' as chat_moments_test;
import 'feature/audio/platform/ear_volume_android_test.dart'
    as ear_volume_android_test;
import 'feature/audio/platform/quiet_modes_system_test.dart'
    as quiet_modes_system_test;
import 'feature/audio/platform/system_tones_android_test.dart'
    as system_tones_android_test;
import 'feature/audio/platform/tone_files_vm_test.dart' as tone_files_vm_test;
import 'feature/audio/widget/chat_ear_test.dart' as chat_ear_test;
import 'feature/audio/widget/chat_once_handover_test.dart'
    as chat_once_handover_test;
import 'feature/audio/widget/chat_once_menu_test.dart' as chat_once_menu_test;
import 'feature/audio/widget/chat_once_own_test.dart' as chat_once_own_test;
import 'feature/audio/widget/chat_once_picture_test.dart'
    as chat_once_picture_test;
import 'feature/audio/widget/chat_once_return_test.dart'
    as chat_once_return_test;
import 'feature/audio/widget/chat_once_round_test.dart' as chat_once_round_test;
import 'feature/audio/widget/chat_once_test.dart' as chat_once_test;
import 'feature/audio/widget/chat_once_video_test.dart' as chat_once_video_test;
import 'feature/audio/widget/chat_opened_test.dart' as chat_opened_test;
import 'feature/audio/widget/chat_paused_seek_test.dart'
    as chat_paused_seek_test;
import 'feature/audio/widget/chat_record_keyboard_test.dart'
    as chat_record_keyboard_test;
import 'feature/audio/widget/chat_record_veil_test.dart'
    as chat_record_veil_test;
import 'feature/audio/widget/chat_recording_test.dart' as chat_recording_test;
import 'feature/audio/widget/chat_round_landing_test.dart'
    as chat_round_landing_test;
import 'feature/audio/widget/chat_send_flight_test.dart'
    as chat_send_flight_test;
import 'feature/audio/widget/chat_sounds_test.dart' as chat_sounds_test;
import 'feature/audio/widget/chat_transcript_time_test.dart'
    as chat_transcript_time_test;
import 'feature/audio/widget/chat_transcripts_test.dart'
    as chat_transcripts_test;
import 'feature/audio/widget/cue_settings_section_test.dart'
    as cue_settings_section_test;
import 'feature/audio/widget/list_sound_bar_test.dart' as list_sound_bar_test;
import 'feature/capabilities/controller/chat_capabilities_binding_test.dart'
    as chat_capabilities_binding_test;
import 'feature/capabilities/controller/chat_panel_availability_test.dart'
    as chat_panel_availability_test;
import 'feature/capabilities/controller/chat_protection_test.dart'
    as chat_protection_test;
import 'feature/chat/controller/chat_actions_test.dart' as chat_actions_test;
import 'feature/chat/controller/chat_file_actions_test.dart'
    as chat_file_actions_test;
import 'feature/chat/controller/chat_open_at_last_read_test.dart'
    as chat_open_at_last_read_test;
import 'feature/chat/controller/chat_open_controller_test.dart'
    as chat_open_controller_test;
import 'feature/chat/controller/chat_reader_test.dart' as chat_reader_test;
import 'feature/chat/controller/chat_search_controller_test.dart'
    as chat_search_controller_test;
import 'feature/chat/controller/chat_session_test.dart' as chat_session_test;
import 'feature/chat/controller/chat_texture_warmer_test.dart'
    as chat_texture_warmer_test;
import 'feature/chat/controller/chat_viewport_insets_test.dart'
    as chat_viewport_insets_test;
import 'feature/chat/controller/unread_boundary_background_test.dart'
    as unread_boundary_background_test;
import 'feature/chat/data/chat_center_band_store_test.dart'
    as chat_center_band_store_test;
import 'feature/chat/data/chat_history_test.dart' as chat_history_test;
import 'feature/chat/data/chat_repository_test.dart' as chat_repository_test;
import 'feature/chat/model/chat_copy_test.dart' as chat_copy_test;
import 'feature/chat/model/chat_messages_copy_format_test.dart'
    as chat_messages_copy_format_test;
import 'feature/chat/widget/bulk_media_send_test.dart' as bulk_media_send_test;
import 'feature/chat/widget/chat_edit_focus_screen_test.dart'
    as chat_edit_focus_screen_test;
import 'feature/chat/widget/chat_facts_screen_test.dart'
    as chat_facts_screen_test;
import 'feature/chat/widget/chat_header_screen_test.dart'
    as chat_header_screen_test;
import 'feature/chat/widget/chat_header_test.dart' as chat_header_test;
import 'feature/chat/widget/chat_history_server_test.dart'
    as chat_history_server_test;
import 'feature/chat/widget/chat_offline_sends_test.dart'
    as chat_offline_sends_test;
import 'feature/chat/widget/chat_open_screen_test.dart'
    as chat_open_screen_test;
import 'feature/chat/widget/chat_opening_chrome_test.dart'
    as chat_opening_chrome_test;
import 'feature/chat/widget/chat_outbox_screen_test.dart'
    as chat_outbox_screen_test;
import 'feature/chat/widget/chat_overlay_back_test.dart'
    as chat_overlay_back_test;
import 'feature/chat/widget/chat_page_gestures_test.dart'
    as chat_page_gestures_test;
import 'feature/chat/widget/chat_preview_expand_test.dart'
    as chat_preview_expand_test;
import 'feature/chat/widget/chat_preview_screen_test.dart'
    as chat_preview_screen_test;
import 'feature/chat/widget/chat_read_on_open_test.dart'
    as chat_read_on_open_test;
import 'feature/chat/widget/chat_read_on_visible_test.dart'
    as chat_read_on_visible_test;
import 'feature/chat/widget/chat_rights_push_screen_test.dart'
    as chat_rights_push_screen_test;
import 'feature/chat/widget/chat_save_tone_test.dart' as chat_save_tone_test;
import 'feature/chat/widget/chat_screen_bodies_test.dart'
    as chat_screen_bodies_test;
import 'feature/chat/widget/chat_screen_media_test.dart'
    as chat_screen_media_test;
import 'feature/chat/widget/chat_screen_source_test.dart'
    as chat_screen_source_test;
import 'feature/chat/widget/chat_scroll_to_bottom_button_test.dart'
    as chat_scroll_to_bottom_button_test;
import 'feature/chat/widget/chat_selection_test.dart' as chat_selection_test;
import 'feature/chat/widget/chat_sound_menu_test.dart' as chat_sound_menu_test;
import 'feature/chat/widget/chat_surfaces_screen_test.dart'
    as chat_surfaces_screen_test;
import 'feature/chat/widget/copy_feedback_test.dart' as copy_feedback_test;
import 'feature/chat/widget/desktop_copy_shortcut_test.dart'
    as desktop_copy_shortcut_test;
import 'feature/chat/widget/desktop_key_focus_test.dart'
    as desktop_key_focus_test;
import 'feature/chat/widget/menu_padding_sites_test.dart'
    as menu_padding_sites_test;
import 'feature/chat/widget/outgoing_status_screen_test.dart'
    as outgoing_status_screen_test;
import 'feature/chat/widget/own_message_test.dart' as own_message_test;
import 'feature/chat/widget/unread_separator_test.dart'
    as unread_separator_test;
import 'feature/chat_list/controller/chat_folders_controller_test.dart'
    as chat_folders_controller_test;
import 'feature/chat_list/controller/chat_list_actions_test.dart'
    as chat_list_actions_test;
import 'feature/chat_list/controller/chat_list_session_test.dart'
    as chat_list_session_test;
import 'feature/chat_list/data/chat_list_filter_writes_test.dart'
    as chat_list_filter_writes_test;
import 'feature/chat_list/data/chat_list_settings_test.dart'
    as chat_list_settings_test;
import 'feature/chat_list/widget/chat_folders_page_test.dart'
    as chat_folders_page_test;
import 'feature/chat_list/widget/chat_list_archive_screen_test.dart'
    as chat_list_archive_screen_test;
import 'feature/chat_list/widget/chat_list_bar_and_tabs_test.dart'
    as chat_list_bar_and_tabs_test;
import 'feature/chat_list/widget/chat_list_commands_screen_test.dart'
    as chat_list_commands_screen_test;
import 'feature/chat_list/widget/chat_list_drop_screen_test.dart'
    as chat_list_drop_screen_test;
import 'feature/chat_list/widget/chat_list_folders_screen_test.dart'
    as chat_list_folders_screen_test;
import 'feature/chat_list/widget/chat_list_header_layout_test.dart'
    as chat_list_header_layout_test;
import 'feature/chat_list/widget/chat_list_header_screen_test.dart'
    as chat_list_header_screen_test;
import 'feature/chat_list/widget/chat_list_held_open_test.dart'
    as chat_list_held_open_test;
import 'feature/chat_list/widget/chat_list_once_screen_test.dart'
    as chat_list_once_screen_test;
import 'feature/chat_list/widget/chat_list_preview_screen_test.dart'
    as chat_list_preview_screen_test;
import 'feature/chat_list/widget/chat_list_swipe_screen_test.dart'
    as chat_list_swipe_screen_test;
import 'feature/chat_list/widget/chat_list_sync_test.dart'
    as chat_list_sync_test;
import 'feature/chat_list/widget/chat_unread_reactions_test.dart'
    as chat_unread_reactions_test;
import 'feature/chat_list/widget/header_tap_burst_test.dart'
    as header_tap_burst_test;
import 'feature/composer/controller/chat_attach_back_test.dart'
    as chat_attach_back_test;
import 'feature/composer/controller/chat_attach_ownership_test.dart'
    as chat_attach_ownership_test;
import 'feature/composer/controller/chat_attach_spam_test.dart'
    as chat_attach_spam_test;
import 'feature/composer/controller/chat_caption_dock_test.dart'
    as chat_caption_dock_test;
import 'feature/composer/controller/chat_draft_options_test.dart'
    as chat_draft_options_test;
import 'feature/composer/controller/chat_drafts_test.dart' as chat_drafts_test;
import 'feature/composer/controller/chat_edit_focus_test.dart'
    as chat_edit_focus_test;
import 'feature/composer/controller/chat_input_wire_test.dart'
    as chat_input_wire_test;
import 'feature/composer/controller/chat_link_preview_test.dart'
    as chat_link_preview_test;
import 'feature/composer/controller/composer_keyboard_intent_host_test.dart'
    as composer_keyboard_intent_host_test;
import 'feature/composer/controller/composer_record_input_test.dart'
    as composer_record_input_test;
import 'feature/composer/controller/composer_session_seams_test.dart'
    as composer_session_seams_test;
import 'feature/composer/controller/composer_session_test.dart'
    as composer_session_test;
import 'feature/composer/controller/files_page_wiring_test.dart'
    as files_page_wiring_test;
import 'feature/composer/controller/mention_suggestions_controller_test.dart'
    as mention_suggestions_controller_test;
import 'feature/composer/controller/panel_playback_hold_test.dart'
    as panel_playback_hold_test;
import 'feature/composer/controller/panel_texture_warmer_test.dart'
    as panel_texture_warmer_test;
import 'feature/composer/controller/pasted_mentions_test.dart'
    as pasted_mentions_test;
import 'feature/composer/data/draft_store_stored_test.dart'
    as draft_store_stored_test;
import 'feature/composer/data/http_open_graph_resolver_test.dart'
    as http_open_graph_resolver_test;
import 'feature/composer/data/local_file_pictures_test.dart'
    as local_file_pictures_test;
import 'feature/composer/data/sent_document_history_test.dart'
    as sent_document_history_test;
import 'feature/composer/model/chat_drop_zones_test.dart'
    as chat_drop_zones_test;
import 'feature/composer/model/spoken_insertion_test.dart'
    as spoken_insertion_test;
import 'feature/composer/widget/chat_box_album_test.dart'
    as chat_box_album_test;
import 'feature/composer/widget/chat_composer_menu_test.dart'
    as chat_composer_menu_test;
import 'feature/composer/widget/chat_composer_paste_toast_test.dart'
    as chat_composer_paste_toast_test;
import 'feature/composer/widget/chat_composer_queries_test.dart'
    as chat_composer_queries_test;
import 'feature/composer/widget/chat_composer_send_test.dart'
    as chat_composer_send_test;
import 'feature/composer/widget/chat_composer_shortcuts_test.dart'
    as chat_composer_shortcuts_test;
import 'feature/composer/widget/chat_composer_spec_test.dart'
    as chat_composer_spec_test;
import 'feature/composer/widget/chat_draft_preview_bubble_test.dart'
    as chat_draft_preview_bubble_test;
import 'feature/composer/widget/link_url_dialog_test.dart'
    as link_url_dialog_test;
import 'feature/composer/widget/panel_keeps_composer_focus_test.dart'
    as panel_keeps_composer_focus_test;
import 'feature/composer/widget/panel_menu_holds_popup_test.dart'
    as panel_menu_holds_popup_test;
import 'feature/composer/widget/panel_scroll_keys_test.dart'
    as panel_scroll_keys_test;
import 'feature/composer/widget/sticker_gif_pages_test.dart'
    as sticker_gif_pages_test;
import 'feature/contacts/controller/contacts_controller_test.dart'
    as contacts_controller_test;
import 'feature/contacts/widget/contacts_page_test.dart' as contacts_page_test;
import 'feature/diagnostics/data/diagnostics_journal_test.dart'
    as diagnostics_journal_test;
import 'feature/diagnostics/widget/diagnostics_page_test.dart'
    as diagnostics_page_test;
import 'feature/feature_layers_test.dart' as feature_layers_test;
import 'feature/initialization/data/account_packs_launch_test.dart'
    as account_packs_launch_test;
import 'feature/initialization/data/app_binding_test.dart' as app_binding_test;
import 'feature/initialization/data/app_migrator_test.dart'
    as app_migrator_test;
import 'feature/initialization/data/error_log_test.dart' as error_log_test;
import 'feature/initialization/data/initialization_awaits_test.dart'
    as initialization_awaits_test;
import 'feature/initialization/data/initialization_test.dart'
    as initialization_test;
import 'feature/initialization/data/initialize_dependencies_test.dart'
    as initialize_dependencies_test;
import 'feature/initialization/data/listener_errors_test.dart'
    as listener_errors_test;
import 'feature/initialization/model/dependencies_test.dart'
    as dependencies_test;
import 'feature/lab/controller/capabilities_switcher_test.dart'
    as capabilities_switcher_test;
import 'feature/lab/controller/lab_texture_host_test.dart'
    as lab_texture_host_test;
import 'feature/lab/controller/outbox_debug_actions_test.dart'
    as outbox_debug_actions_test;
import 'feature/lab/controller/save_debug_actions_test.dart'
    as save_debug_actions_test;
import 'feature/lab/controller/scroll_lab_glass_test.dart'
    as scroll_lab_glass_test;
import 'feature/lab/data/lab_composition_test.dart' as lab_composition_test;
import 'feature/lab/data/lab_net_test.dart' as lab_net_test;
import 'feature/lab/data/network_cut_test.dart' as network_cut_test;
import 'feature/lab/data/pointer_tape_test.dart' as pointer_tape_test;
import 'feature/lab/widget/chat_debug_sheet_test.dart' as chat_debug_sheet_test;
import 'feature/lab/widget/chat_server_script_sheet_test.dart'
    as chat_server_script_sheet_test;
import 'feature/lab/widget/outbox_debug_panel_test.dart'
    as outbox_debug_panel_test;
import 'feature/lab/widget/reaction_debug_sheet_test.dart'
    as reaction_debug_sheet_test;
import 'feature/lab/widget/save_debug_panel_test.dart' as save_debug_panel_test;
import 'feature/lab/widget/streaming_screen_test.dart' as streaming_screen_test;
import 'feature/media_editor/controller/chat_attach_edit_test.dart'
    as chat_attach_edit_test;
import 'feature/media_editor/controller/chat_media_edit_test.dart'
    as chat_media_edit_test;
import 'feature/media_editor/controller/editor_content_test.dart'
    as editor_content_test;
import 'feature/media_editor/data/app_pictures_test.dart' as app_pictures_test;
import 'feature/media_editor/data/attach_edits_test.dart' as attach_edits_test;
import 'feature/media_editor/data/kept_edits_test.dart' as kept_edits_test;
import 'feature/media_editor/data/moving_content_test.dart'
    as moving_content_test;
import 'feature/media_editor/model/editor_typefaces_test.dart'
    as editor_typefaces_test;
import 'feature/media_editor/widget/app_editor_skin_test.dart'
    as app_editor_skin_test;
import 'feature/media_editor/widget/chat_edit_picture_test.dart'
    as chat_edit_picture_test;
import 'feature/media_editor/widget/chat_media_edit_screen_test.dart'
    as chat_media_edit_screen_test;
import 'feature/media_editor/widget/editor_emoji_panel_test.dart'
    as editor_emoji_panel_test;
import 'feature/media_save/controller/chat_media_saves_test.dart'
    as chat_media_saves_test;
import 'feature/media_save/controller/chat_save_feedback_test.dart'
    as chat_save_feedback_test;
import 'feature/media_save/controller/chat_save_menu_test.dart'
    as chat_save_menu_test;
import 'feature/media_save/controller/selection_save_test.dart'
    as selection_save_test;
import 'feature/media_save/controller/viewer_save_test.dart'
    as viewer_save_test;
import 'feature/media_save/data/chat_save_wiring_test.dart'
    as chat_save_wiring_test;
import 'feature/media_save/data/library_file_save_test.dart'
    as library_file_save_test;
import 'feature/media_save/data/local_content_save_test.dart'
    as local_content_save_test;
import 'feature/media_save/data/own_item_save_test.dart' as own_item_save_test;
import 'feature/media_save/model/chat_save_entries_test.dart'
    as chat_save_entries_test;
import 'feature/media_stack/controller/scrolling_surfaces_test.dart'
    as scrolling_surfaces_test;
import 'feature/media_stack/controller/system_reduced_motion_test.dart'
    as system_reduced_motion_test;
import 'feature/media_stack/data/capture_media_test.dart' as capture_media_test;
import 'feature/media_stack/data/glyph_probe_wiring_test.dart'
    as glyph_probe_wiring_test;
import 'feature/media_stack/data/lottie_playback_cache_test.dart'
    as lottie_playback_cache_test;
import 'feature/media_stack/data/lottie_playback_pixel_test.dart'
    as lottie_playback_pixel_test;
import 'feature/media_stack/data/lottie_playback_test.dart'
    as lottie_playback_test;
import 'feature/media_stack/data/video_playback_pixel_test.dart'
    as video_playback_pixel_test;
import 'feature/media_stack/data/video_playback_test.dart'
    as video_playback_test;
import 'feature/media_viewer/data/chat_media_history_test.dart'
    as chat_media_history_test;
import 'feature/media_viewer/data/chat_media_viewer_test.dart'
    as chat_media_viewer_test;
import 'feature/media_viewer/data/chat_wide_viewer_test.dart'
    as chat_wide_viewer_test;
import 'feature/media_viewer/data/viewer_open_time_test.dart'
    as viewer_open_time_test;
import 'feature/message/controller/available_reactions_controller_test.dart'
    as available_reactions_controller_test;
import 'feature/message/data/available_reactions_setting_test.dart'
    as available_reactions_setting_test;
import 'feature/message/data/message_settings_test.dart'
    as message_settings_test;
import 'feature/message/data/quick_reaction_setting_test.dart'
    as quick_reaction_setting_test;
import 'feature/message/data/spoiler_round_trip_test.dart'
    as spoiler_round_trip_test;
import 'feature/message/model/chat_received_link_preview_test.dart'
    as chat_received_link_preview_test;
import 'feature/message/model/document_embed_test.dart' as document_embed_test;
import 'feature/message/model/large_emoji_test.dart' as large_emoji_test;
import 'feature/message/model/link_activation_test.dart'
    as link_activation_test;
import 'feature/message/model/message_body_context_test.dart'
    as message_body_context_test;
import 'feature/message/model/message_delivery_test.dart'
    as message_delivery_test;
import 'feature/message/model/message_editability_test.dart'
    as message_editability_test;
import 'feature/message/model/message_tokens_test.dart' as message_tokens_test;
import 'feature/message/model/reference_media_sizes_test.dart'
    as reference_media_sizes_test;
import 'feature/message/widget/body_prefill_test.dart' as body_prefill_test;
import 'feature/message/widget/cached_label_test.dart' as cached_label_test;
import 'feature/message/widget/delivery_mark_motion_test.dart'
    as delivery_mark_motion_test;
import 'feature/message/widget/document_drawing_test.dart'
    as document_drawing_test;
import 'feature/message/widget/document_row_bubble_test.dart'
    as document_row_bubble_test;
import 'feature/message/widget/emoji_message/emoji_chrome_test.dart'
    as emoji_chrome_test;
import 'feature/message/widget/emoji_message/emoji_service_colors_test.dart'
    as emoji_service_colors_test;
import 'feature/message/widget/emoji_message_golden_test.dart'
    as emoji_message_golden_test;
import 'feature/message/widget/emoji_message_test.dart' as emoji_message_test;
import 'feature/message/widget/emoji_selection_clear_test.dart'
    as emoji_selection_clear_test;
import 'feature/message/widget/failed_badge_style_test.dart'
    as failed_badge_style_test;
import 'feature/message/widget/failed_meta_row_test.dart'
    as failed_meta_row_test;
import 'feature/message/widget/link_preview_card_containment_test.dart'
    as link_preview_card_containment_test;
import 'feature/message/widget/link_preview_row_width_test.dart'
    as link_preview_row_width_test;
import 'feature/message/widget/lottie_sticker_message_test.dart'
    as lottie_sticker_message_test;
import 'feature/message/widget/media_bubble_test.dart' as media_bubble_test;
import 'feature/message/widget/media_containment_test.dart'
    as media_containment_test;
import 'feature/message/widget/media_time_pill_test.dart'
    as media_time_pill_test;
import 'feature/message/widget/message_bubble_bodies_test.dart'
    as message_bubble_bodies_test;
import 'feature/message/widget/message_bubble_edit_transition_test.dart'
    as message_bubble_edit_transition_test;
import 'feature/message/widget/message_bubble_markdown_registration_test.dart'
    as message_bubble_markdown_registration_test;
import 'feature/message/widget/message_bubble_test.dart' as message_bubble_test;
import 'feature/message/widget/message_markdown_theme_test.dart'
    as markdown_theme_test;
import 'feature/message/widget/message_reaction_answer_test.dart'
    as message_reaction_answer_test;
import 'feature/message/widget/message_reaction_chips_test.dart'
    as message_reaction_chips_test;
import 'feature/message/widget/message_reaction_table_test.dart'
    as message_reaction_table_test;
import 'feature/message/widget/message_row_frame_test.dart'
    as message_row_frame_test;
import 'feature/message/widget/message_tokens_scope_test.dart'
    as message_tokens_scope_test;
import 'feature/message/widget/message_widgets_golden_test.dart'
    as widgets_golden_test;
import 'feature/message/widget/outgoing_album_fill_test.dart'
    as outgoing_album_fill_test;
import 'feature/message/widget/outgoing_badge_rtl_test.dart'
    as outgoing_badge_rtl_test;
import 'feature/message/widget/outgoing_media_bubble_test.dart'
    as outgoing_media_bubble_test;
import 'feature/message/widget/outgoing_row_appearance_test.dart'
    as outgoing_row_appearance_test;
import 'feature/message/widget/round_row_test.dart' as round_row_test;
import 'feature/message/widget/seek_page_swipe_test.dart'
    as seek_page_swipe_test;
import 'feature/message/widget/selection_shift_test.dart'
    as selection_shift_test;
import 'feature/message/widget/static_sticker_message_test.dart'
    as static_sticker_message_test;
import 'feature/message/widget/status_click_test.dart' as status_click_test;
import 'feature/message/widget/video_sticker_message_test.dart'
    as video_sticker_message_test;
import 'feature/message_menu/controller/message_menu_save_tone_test.dart'
    as message_menu_save_tone_test;
import 'feature/message_menu/controller/message_menu_session_album_item_test.dart'
    as message_menu_session_album_item_test;
import 'feature/message_menu/controller/message_menu_session_offer_test.dart'
    as message_menu_session_offer_test;
import 'feature/message_menu/controller/message_menu_session_test.dart'
    as message_menu_session_test;
import 'feature/message_menu/controller/sending_item_menu_test.dart'
    as sending_item_menu_test;
import 'feature/message_menu/model/message_menu_media_test.dart'
    as message_menu_media_test;
import 'feature/message_menu/widget/emoji_message_menu_golden_test.dart'
    as emoji_message_menu_golden_test;
import 'feature/message_menu/widget/emoji_message_menu_test.dart'
    as emoji_message_menu_test;
import 'feature/message_menu/widget/message_contains_emoji_button_test.dart'
    as message_contains_emoji_button_test;
import 'feature/message_menu/widget/message_reaction_picker_test.dart'
    as message_reaction_picker_test;
import 'feature/message_menu/widget/message_reactors_server_test.dart'
    as message_reactors_server_test;
import 'feature/notifications/controller/account_notifications_test.dart'
    as account_notifications_test;
import 'feature/notifications/controller/app_notification_sink_test.dart'
    as app_notification_sink_test;
import 'feature/notifications/controller/notification_access_controller_test.dart'
    as notification_access_controller_test;
import 'feature/notifications/controller/notification_prompt_test.dart'
    as notification_prompt_test;
import 'feature/notifications/data/notification_settings_server_test.dart'
    as notification_settings_server_test;
import 'feature/notifications/data/notification_settings_store_test.dart'
    as notification_settings_store_test;
import 'feature/notifications/data/push_notices_test.dart' as push_notices_test;
import 'feature/notifications/platform/notice_answers_vm_test.dart'
    as notice_answers_vm_test;
import 'feature/notifications/platform/platform_notifications_vm_test.dart'
    as platform_notifications_vm_test;
import 'feature/notifications/widget/notice_sound_row_test.dart'
    as notice_sound_row_test;
import 'feature/notifications/widget/notification_prompt_gate_test.dart'
    as notification_prompt_gate_test;
import 'feature/notifications/widget/notification_settings_section_test.dart'
    as notification_settings_section_test;
import 'feature/notifications/widget/notification_suggestion_test.dart'
    as notification_suggestion_test;
import 'feature/outbox/controller/action_log_test.dart' as action_log_test;
import 'feature/outbox/controller/app_outbox_eviction_test.dart'
    as app_outbox_eviction_test;
import 'feature/outbox/controller/app_outbox_sync_test.dart'
    as app_outbox_sync_test;
import 'feature/outbox/controller/app_outbox_test.dart' as app_outbox_test;
import 'feature/outbox/controller/backend_outbox_test.dart'
    as backend_outbox_test;
import 'feature/outbox/controller/edited_photo_send_test.dart'
    as edited_photo_send_test;
import 'feature/outbox/controller/edited_video_send_test.dart'
    as edited_video_send_test;
import 'feature/outbox/controller/held_answer_test.dart' as held_answer_test;
import 'feature/outbox/controller/library_upload_reuse_test.dart'
    as library_upload_reuse_test;
import 'feature/outbox/controller/lost_photo_edit_test.dart'
    as lost_photo_edit_test;
import 'feature/outbox/controller/lost_video_edit_test.dart'
    as lost_video_edit_test;
import 'feature/outbox/controller/media_send_test.dart' as media_send_test;
import 'feature/outbox/controller/message_reactions_test.dart'
    as message_reactions_test;
import 'feature/outbox/controller/outbox_chat_test.dart' as outbox_chat_test;
import 'feature/outbox/controller/outbox_media_edits_test.dart'
    as outbox_media_edits_test;
import 'feature/outbox/controller/outbox_restart_test.dart'
    as outbox_restart_test;
import 'feature/outbox/controller/outgoing_picture_test.dart'
    as outgoing_picture_test;
import 'feature/outbox/controller/outgoing_time_test.dart'
    as outgoing_time_test;
import 'feature/outbox/controller/pending_edits_test.dart'
    as pending_edits_test;
import 'feature/outbox/controller/send_order_test.dart' as send_order_test;
import 'feature/outbox/controller/unsent_messages_test.dart'
    as unsent_messages_test;
import 'feature/outbox/controller/work_files_test.dart' as work_files_test;
import 'feature/outbox/data/app_transfers_test.dart' as app_transfers_test;
import 'feature/outbox/data/local_id_store_test.dart' as local_id_store_test;
import 'feature/outbox/data/outgoing_media_test.dart' as outgoing_media_test;
import 'feature/outbox/data/send_progress_test.dart' as send_progress_test;
import 'feature/outbox/data/sent_files_test.dart' as sent_files_test;
import 'feature/outbox/widget/source_lost_prompt_test.dart'
    as source_lost_prompt_test;
import 'feature/packs/data/account_packs_test.dart' as account_packs_test;
import 'feature/packs/data/chat_pack_targets_test.dart'
    as chat_pack_targets_test;
import 'feature/packs/data/corpus_sticker_pack_test.dart'
    as corpus_sticker_pack_test;
import 'feature/packs/data/deferred_library_view_test.dart'
    as deferred_library_view_test;
import 'feature/packs/data/giphy_client_test.dart' as giphy_client_test;
import 'feature/packs/data/giphy_content_test.dart' as giphy_content_test;
import 'feature/packs/data/giphy_gif_source_test.dart' as giphy_gif_source_test;
import 'feature/packs/data/held_content_test.dart' as held_content_test;
import 'feature/packs/data/installed_packs_source_test.dart'
    as installed_packs_source_test;
import 'feature/packs/data/joined_collection_source_test.dart'
    as joined_collection_source_test;
import 'feature/packs/data/known_content_test.dart' as known_content_test;
import 'feature/packs/data/library_content_source_test.dart'
    as library_content_source_test;
import 'feature/packs/data/library_files_test.dart' as library_files_test;
import 'feature/packs/data/lottie_sticker_pipeline_test.dart'
    as lottie_sticker_pipeline_test;
import 'feature/packs/data/shipped_packs_seed_test.dart'
    as shipped_packs_seed_test;
import 'feature/packs/data/static_sticker_pipeline_test.dart'
    as static_sticker_pipeline_test;
import 'feature/packs/widget/chat_pack_sheets_test.dart'
    as chat_pack_sheets_test;
import 'feature/settings/controller/cache_clear_controller_test.dart'
    as cache_clear_controller_test;
import 'feature/settings/widget/notes_dialog_test.dart' as notes_dialog_test;
import 'feature/settings/widget/quick_reaction_settings_test.dart'
    as quick_reaction_settings_test;
import 'feature/settings/widget/settings_page_test.dart' as settings_page_test;
import 'feature/speech/controller/app_speech_test.dart' as app_speech_test;
import 'feature/speech/data/device_speech_engine_test.dart'
    as device_speech_engine_test;
import 'feature/speech/data/last_heard_language_stored_test.dart'
    as last_heard_language_stored_test;
import 'feature/speech/data/likely_languages_test.dart'
    as likely_languages_test;
import 'feature/speech/data/speech_models_start_test.dart'
    as speech_models_start_test;
import 'feature/speech/widget/chat_live_text_test.dart' as chat_live_text_test;
import 'feature/speech/widget/chat_speech_settings_test.dart'
    as chat_speech_settings_test;
import 'feature/wallpaper/data/downloaded_pattern_test.dart'
    as downloaded_pattern_test;
import 'flicker/gif_return_test.dart' as gif_return_test;
import 'flicker/hidden_panel_textures_test.dart' as hidden_panel_textures_test;
import 'flicker/pack_sheet_panel_flicker_test.dart'
    as pack_sheet_panel_flicker_test;
import 'flicker/pager_page_textures_test.dart' as pager_page_textures_test;
import 'flicker/panel_flash_test.dart' as panel_flash_test;
import 'flicker/panel_scroll_restart_test.dart' as panel_scroll_restart_test;
import 'flicker/panel_video_return_test.dart' as panel_video_return_test;
import 'flicker/playback_starvation_test.dart' as playback_starvation_test;
import 'flicker/shade_resume_test.dart' as shade_resume_test;
import 'flicker/strip_reopen_test.dart' as strip_reopen_test;
import 'flicker/thumbnail_fade_test.dart' as thumbnail_fade_test;
import 'panel_perf/acceptance_runner_test.dart'
    as panel_perf_acceptance_runner_test;
import 'panel_perf/acceptance_test.dart' as panel_perf_acceptance_test;
import 'panel_perf/frame_metrics_test.dart' as panel_perf_frame_metrics_test;
import 'panel_perf/report_test.dart' as panel_perf_report_test;
import 'platform/host_declarations_test.dart' as host_declarations_test;

void main() {
  group('backend/mention_directory_test.dart', mention_directory_test.main);
  group('backend/chat_history_remote_test.dart', chat_history_remote_test.main);
  group('feature/audio/data/hint_counts_test.dart', hint_counts_test.main);
  group(
    'feature/audio/data/outgoing_recording_test.dart',
    outgoing_recording_test.main,
  );
  group(
    'feature/audio/data/page_recordings_test.dart',
    page_recordings_test.main,
  );
  group(
    'feature/chat/controller/chat_actions_test.dart',
    chat_actions_test.main,
  );
  group('feature/chat/data/chat_history_test.dart', chat_history_test.main);
  group('feature/chat/widget/chat_header_test.dart', chat_header_test.main);
  group(
    'feature/chat/widget/chat_surfaces_screen_test.dart',
    chat_surfaces_screen_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_held_open_test.dart',
    chat_list_held_open_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_once_screen_test.dart',
    chat_list_once_screen_test.main,
  );
  group(
    'feature/chat/widget/chat_preview_expand_test.dart',
    chat_preview_expand_test.main,
  );
  group(
    'feature/chat/widget/chat_preview_screen_test.dart',
    chat_preview_screen_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_archive_screen_test.dart',
    chat_list_archive_screen_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_bar_and_tabs_test.dart',
    chat_list_bar_and_tabs_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_commands_screen_test.dart',
    chat_list_commands_screen_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_folders_screen_test.dart',
    chat_list_folders_screen_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_header_layout_test.dart',
    chat_list_header_layout_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_header_screen_test.dart',
    chat_list_header_screen_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_preview_screen_test.dart',
    chat_list_preview_screen_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_swipe_screen_test.dart',
    chat_list_swipe_screen_test.main,
  );
  group(
    'feature/chat/widget/chat_read_on_open_test.dart',
    chat_read_on_open_test.main,
  );
  group(
    'feature/chat/widget/chat_read_on_visible_test.dart',
    chat_read_on_visible_test.main,
  );
  group(
    'feature/composer/controller/composer_record_input_test.dart',
    composer_record_input_test.main,
  );
  group(
    'feature/message/widget/document_row_bubble_test.dart',
    document_row_bubble_test.main,
  );
  group(
    'feature/message/model/reference_media_sizes_test.dart',
    reference_media_sizes_test.main,
  );
  group(
    'feature/lab/widget/streaming_screen_test.dart',
    streaming_screen_test.main,
  );
  group(
    'feature/diagnostics/data/diagnostics_journal_test.dart',
    diagnostics_journal_test.main,
  );
  group(
    'feature/diagnostics/widget/diagnostics_page_test.dart',
    diagnostics_page_test.main,
  );
  group(
    'feature/notifications/controller/account_notifications_test.dart',
    account_notifications_test.main,
  );
  group(
    'feature/notifications/controller/app_notification_sink_test.dart',
    app_notification_sink_test.main,
  );
  group(
    'feature/notifications/platform/notice_answers_vm_test.dart',
    notice_answers_vm_test.main,
  );
  group(
    'feature/notifications/platform/platform_notifications_vm_test.dart',
    platform_notifications_vm_test.main,
  );
  group(
    'feature/notifications/widget/notification_suggestion_test.dart',
    notification_suggestion_test.main,
  );
  group(
    'feature/notifications/widget/notification_settings_section_test.dart',
    notification_settings_section_test.main,
  );
  group(
    'feature/notifications/data/notification_settings_store_test.dart',
    notification_settings_store_test.main,
  );
  group(
    'common/storage/notify_settings_codec_test.dart',
    notify_settings_codec_test.main,
  );
  group(
    'feature/notifications/data/push_notices_test.dart',
    push_notices_test.main,
  );
  group(
    'backend/supabase/presence_source_supabase_test.dart',
    presence_source_supabase_test.main,
  );
  group('backend/fake/presence_source_test.dart', presence_source_test.main);
  group('flicker/gif_return_test.dart', gif_return_test.main);
  group(
    'flicker/hidden_panel_textures_test.dart',
    hidden_panel_textures_test.main,
  );
  group(
    'flicker/pack_sheet_panel_flicker_test.dart',
    pack_sheet_panel_flicker_test.main,
  );
  group('flicker/pager_page_textures_test.dart', pager_page_textures_test.main);
  group('flicker/panel_flash_test.dart', panel_flash_test.main);
  group(
    'flicker/panel_scroll_restart_test.dart',
    panel_scroll_restart_test.main,
  );
  group('flicker/panel_video_return_test.dart', panel_video_return_test.main);
  group('flicker/playback_starvation_test.dart', playback_starvation_test.main);
  group('flicker/shade_resume_test.dart', shade_resume_test.main);
  group('flicker/strip_reopen_test.dart', strip_reopen_test.main);
  group('flicker/thumbnail_fade_test.dart', thumbnail_fade_test.main);
  group(
    'feature/initialization/data/app_binding_test.dart',
    app_binding_test.main,
  );
  group(
    'feature/app/widget/app_chrome_text_test.dart',
    app_chrome_text_test.main,
  );
  group('feature/app/data/app_stores_test.dart', app_stores_test.main);
  group(
    'feature/app/model/app_platform_policy_test.dart',
    app_platform_policy_test.main,
  );
  group(
    'feature/initialization/data/account_packs_launch_test.dart',
    account_packs_launch_test.main,
  );
  group(
    'feature/initialization/data/initialization_awaits_test.dart',
    initialization_awaits_test.main,
  );
  group(
    'feature/initialization/data/initialize_dependencies_test.dart',
    initialize_dependencies_test.main,
  );
  group(
    'feature/initialization/model/dependencies_test.dart',
    dependencies_test.main,
  );
  group(
    'common/router/app_surface_keyboard_test.dart',
    app_surface_keyboard_test.main,
  );
  group(
    'feature/initialization/data/initialization_test.dart',
    initialization_test.main,
  );
  group(
    'feature/app/widget/app_media_loading_style_test.dart',
    app_media_loading_style_test.main,
  );
  group('common/config/app_config_test.dart', app_config_test.main);
  group('common/platform/cache_directory_test.dart', cache_directory_test.main);
  group(
    'common/storage/drift_web_assets_test.dart',
    drift_web_assets_test.main,
  );
  group('feature/initialization/data/error_log_test.dart', error_log_test.main);
  group(
    'common/storage/chat_facts_codec_test.dart',
    chat_facts_codec_test.main,
  );
  group(
    'common/storage/chat_rights_codec_test.dart',
    chat_rights_codec_test.main,
  );
  group('common/storage/chat_records_test.dart', chat_records_test.main);
  group('common/storage/stored_setting_test.dart', stored_setting_test.main);
  group('common/storage/database_test.dart', database_test.main);
  group('common/router/app_navigator_test.dart', app_navigator_test.main);
  group('common/router/app_page_route_test.dart', app_page_route_test.main);
  group('common/router/app_sheet_test.dart', app_sheet_test.main);
  group(
    'feature/chat_list/widget/header_tap_burst_test.dart',
    header_tap_burst_test.main,
  );
  group(
    'feature/lab/widget/chat_debug_sheet_test.dart',
    chat_debug_sheet_test.main,
  );
  group('drift/app/migration_test.dart', migration_test.main);
  group(
    'feature/initialization/data/app_migrator_test.dart',
    app_migrator_test.main,
  );
  group(
    'feature/initialization/data/listener_errors_test.dart',
    listener_errors_test.main,
  );
  group(
    'feature/media_stack/data/lottie_playback_cache_test.dart',
    lottie_playback_cache_test.main,
  );
  group(
    'feature/media_stack/data/lottie_playback_pixel_test.dart',
    lottie_playback_pixel_test.main,
  );
  group(
    'feature/media_stack/data/lottie_playback_test.dart',
    lottie_playback_test.main,
  );
  group(
    'feature/notifications/widget/notification_prompt_gate_test.dart',
    notification_prompt_gate_test.main,
  );
  group(
    'feature/notifications/controller/notification_prompt_test.dart',
    notification_prompt_test.main,
  );
  group(
    'feature/app/controller/chat_open_router_test.dart',
    chat_open_router_test.main,
  );
  group(
    'feature/app/controller/overlay_pause_observer_test.dart',
    overlay_pause_observer_test.main,
  );
  group(
    'feature/media_stack/controller/scrolling_surfaces_test.dart',
    scrolling_surfaces_test.main,
  );
  group(
    'feature/media_stack/controller/system_reduced_motion_test.dart',
    system_reduced_motion_test.main,
  );
  group(
    'feature/media_stack/data/video_playback_pixel_test.dart',
    video_playback_pixel_test.main,
  );
  group(
    'feature/media_stack/data/video_playback_test.dart',
    video_playback_test.main,
  );
  group(
    'feature/chat/data/chat_center_band_store_test.dart',
    chat_center_band_store_test.main,
  );
  group('chat_perf/churn_test.dart', chat_perf_churn_test.main);
  group('chat_perf/corpus_test.dart', chat_perf_corpus_test.main);
  group('chat_perf/ime_scenarios_test.dart', chat_perf_ime_scenarios_test.main);
  group('chat_perf/keyboard_ramp_test.dart', chat_perf_keyboard_ramp_test.main);
  group(
    'chat_perf/keyboard_scenarios_test.dart',
    chat_perf_keyboard_scenarios_test.main,
  );
  group('chat_perf/metrics_test.dart', chat_perf_metrics_test.main);
  group('chat_perf/registry_test.dart', chat_perf_registry_test.main);
  group(
    'chat_perf/report_document_test.dart',
    chat_perf_report_document_test.main,
  );
  group(
    'chat_perf/runner_fingerprint_test.dart',
    chat_perf_runner_fingerprint_test.main,
  );
  group('chat_perf/runner_gates_test.dart', chat_perf_runner_gates_test.main);
  group(
    'chat_perf/runner_lock_retry_test.dart',
    chat_perf_runner_lock_retry_test.main,
  );
  group(
    'chat_perf/runner_verdict_test.dart',
    chat_perf_runner_verdict_test.main,
  );
  group(
    'chat_perf/scenario_index_test.dart',
    chat_perf_scenario_index_test.main,
  );
  group(
    'chat_perf/scroll_scenarios_test.dart',
    chat_perf_scroll_scenarios_test.main,
  );
  group(
    'chat_perf/selection_scenarios_test.dart',
    chat_perf_selection_scenarios_test.main,
  );
  group('chat_perf/scale_test.dart', chat_perf_scale_test.main);
  group('chat_perf/semantics_test.dart', chat_perf_semantics_test.main);
  group('chat_perf/table_test.dart', chat_perf_table_test.main);
  group('chat_perf/trace_counts_test.dart', chat_perf_trace_counts_test.main);
  group(
    'feature/chat/controller/chat_viewport_insets_test.dart',
    chat_viewport_insets_test.main,
  );
  group(
    'feature/chat/widget/menu_padding_sites_test.dart',
    menu_padding_sites_test.main,
  );
  group(
    'feature/message/model/message_editability_test.dart',
    message_editability_test.main,
  );
  group(
    'feature/message/model/message_delivery_test.dart',
    message_delivery_test.main,
  );
  group(
    'feature/outbox/data/local_id_store_test.dart',
    local_id_store_test.main,
  );
  group('feature/outbox/controller/app_outbox_test.dart', app_outbox_test.main);
  group(
    'feature/outbox/controller/outbox_chat_test.dart',
    outbox_chat_test.main,
  );
  group(
    'feature/outbox/controller/unsent_messages_test.dart',
    unsent_messages_test.main,
  );
  group('feature/outbox/controller/action_log_test.dart', action_log_test.main);
  group(
    'feature/outbox/controller/pending_edits_test.dart',
    pending_edits_test.main,
  );
  group(
    'feature/outbox/controller/app_outbox_eviction_test.dart',
    app_outbox_eviction_test.main,
  );
  group(
    'feature/outbox/controller/outbox_restart_test.dart',
    outbox_restart_test.main,
  );
  group(
    'common/model/message_edit_item_test.dart',
    message_edit_item_test.main,
  );
  group('common/model/outgoing_payload_test.dart', outgoing_payload_test.main);
  group(
    'feature/outbox/controller/outgoing_time_test.dart',
    outgoing_time_test.main,
  );
  group(
    'feature/outbox/controller/held_answer_test.dart',
    held_answer_test.main,
  );
  group('feature/outbox/data/app_transfers_test.dart', app_transfers_test.main);
  group(
    'feature/message/widget/failed_badge_style_test.dart',
    failed_badge_style_test.main,
  );
  group(
    'feature/message/widget/failed_meta_row_test.dart',
    failed_meta_row_test.main,
  );
  group(
    'feature/outbox/controller/library_upload_reuse_test.dart',
    library_upload_reuse_test.main,
  );
  group(
    'feature/outbox/controller/backend_outbox_test.dart',
    backend_outbox_test.main,
  );
  group('feature/outbox/controller/send_order_test.dart', send_order_test.main);
  group('feature/outbox/controller/media_send_test.dart', media_send_test.main);
  group(
    'feature/message/widget/outgoing_badge_rtl_test.dart',
    outgoing_badge_rtl_test.main,
  );
  group(
    'feature/chat/widget/outgoing_status_screen_test.dart',
    outgoing_status_screen_test.main,
  );
  group(
    'feature/outbox/data/outgoing_media_test.dart',
    outgoing_media_test.main,
  );
  group(
    'feature/message/widget/delivery_mark_motion_test.dart',
    delivery_mark_motion_test.main,
  );
  group(
    'feature/message/widget/outgoing_album_fill_test.dart',
    outgoing_album_fill_test.main,
  );
  group(
    'feature/message/widget/outgoing_media_bubble_test.dart',
    outgoing_media_bubble_test.main,
  );
  group(
    'feature/outbox/controller/outgoing_picture_test.dart',
    outgoing_picture_test.main,
  );
  group(
    'feature/message/widget/outgoing_row_appearance_test.dart',
    outgoing_row_appearance_test.main,
  );
  group('backend/fake/upload_transport_test.dart', upload_transport_test.main);
  group(
    'backend/fake/chat_server_requests_test.dart',
    chat_server_requests_test.main,
  );
  group('backend/fake/chat_server_move_test.dart', chat_server_move_test.main);
  group('backend/fake/chat_server_test.dart', chat_server_test.main);
  group('backend/fake/longer_history_test.dart', longer_history_test.main);
  group(
    'feature/account/controller/account_connection_test.dart',
    connection_status_test.main,
  );
  group(
    'feature/lab/widget/chat_server_script_sheet_test.dart',
    chat_server_script_sheet_test.main,
  );
  group(
    'feature/media_save/model/chat_save_entries_test.dart',
    chat_save_entries_test.main,
  );
  group(
    'feature/media_save/controller/chat_media_saves_test.dart',
    chat_media_saves_test.main,
  );
  group(
    'feature/media_save/controller/chat_save_feedback_test.dart',
    chat_save_feedback_test.main,
  );
  group(
    'feature/media_save/controller/chat_save_menu_test.dart',
    chat_save_menu_test.main,
  );
  group(
    'feature/media_save/controller/selection_save_test.dart',
    selection_save_test.main,
  );
  group(
    'feature/media_save/data/chat_save_wiring_test.dart',
    chat_save_wiring_test.main,
  );
  group(
    'feature/account/controller/backend_account_sync_test.dart',
    backend_account_sync_test.main,
  );
  group(
    'feature/account/data/account_drafts_test.dart',
    account_drafts_test.main,
  );
  group(
    'backend/supabase/backend_adapter_test.dart',
    backend_adapter_test.main,
  );
  group('backend/supabase/backend_client_test.dart', backend_client_test.main);
  group(
    'backend/supabase/backend_request_adapter_test.dart',
    backend_request_adapter_test.main,
  );
  group(
    'backend/supabase/backend_transport_supabase_test.dart',
    backend_transport_supabase_test.main,
  );
  group(
    'backend/supabase/dto/backend_error_dto_test.dart',
    backend_error_dto_test.main,
  );
  group(
    'backend/supabase/dto/backend_message_dto_test.dart',
    backend_message_dto_test.main,
  );
  group(
    'backend/supabase/dto/backend_presence_dto_test.dart',
    backend_presence_dto_test.main,
  );
  group(
    'backend/supabase/dto/backend_settings_dto_test.dart',
    backend_settings_dto_test.main,
  );
  group(
    'backend/supabase/dto/backend_sync_dto_test.dart',
    backend_sync_dto_test.main,
  );
  group(
    'backend/supabase/sync_source_supabase_test.dart',
    sync_source_supabase_test.main,
  );
  group(
    'feature/chat_list/widget/chat_list_sync_test.dart',
    chat_list_sync_test.main,
  );
  group(
    'backend/fake/sync_source_state_test.dart',
    sync_source_state_test.main,
  );
  group('backend/fake/sync_source_test.dart', sync_source_test.main);
  group(
    'feature/chat_list/controller/chat_list_actions_test.dart',
    chat_list_actions_test.main,
  );
  group(
    'feature/chat_list/controller/chat_list_session_test.dart',
    chat_list_session_test.main,
  );
  group(
    'feature/chat_list/data/chat_list_filter_writes_test.dart',
    chat_list_filter_writes_test.main,
  );
  group(
    'feature/chat_list/data/chat_list_settings_test.dart',
    chat_list_settings_test.main,
  );
  group(
    'feature/outbox/controller/app_outbox_sync_test.dart',
    app_outbox_sync_test.main,
  );
  group(
    'backend/supabase/backend_transport_observed_test.dart',
    backend_transport_observed_test.main,
  );
  group(
    'feature/composer/data/local_file_pictures_test.dart',
    local_file_pictures_test.main,
  );
  group(
    'feature/composer/data/sent_document_history_test.dart',
    sent_document_history_test.main,
  );
  group(
    'feature/composer/controller/files_page_wiring_test.dart',
    files_page_wiring_test.main,
  );
  group(
    'feature/chat/controller/chat_file_actions_test.dart',
    chat_file_actions_test.main,
  );
  group(
    'feature/media_save/data/local_content_save_test.dart',
    local_content_save_test.main,
  );
  group(
    'feature/media_save/data/own_item_save_test.dart',
    own_item_save_test.main,
  );
  group(
    'feature/lab/controller/save_debug_actions_test.dart',
    save_debug_actions_test.main,
  );
  group(
    'feature/lab/widget/save_debug_panel_test.dart',
    save_debug_panel_test.main,
  );
  group(
    'feature/media_save/controller/viewer_save_test.dart',
    viewer_save_test.main,
  );
  group(
    'feature/lab/controller/outbox_debug_actions_test.dart',
    outbox_debug_actions_test.main,
  );
  group(
    'feature/lab/widget/outbox_debug_panel_test.dart',
    outbox_debug_panel_test.main,
  );
  group(
    'feature/message_menu/controller/sending_item_menu_test.dart',
    sending_item_menu_test.main,
  );
  group(
    'feature/outbox/widget/source_lost_prompt_test.dart',
    source_lost_prompt_test.main,
  );
  group(
    'feature/chat/widget/bulk_media_send_test.dart',
    bulk_media_send_test.main,
  );
  group('feature/chat/widget/own_message_test.dart', own_message_test.main);
  group(
    'feature/chat/widget/chat_outbox_screen_test.dart',
    chat_outbox_screen_test.main,
  );
  group(
    'common/model/chat_message_preview_test.dart',
    chat_message_preview_test.main,
  );
  group(
    'common/model/sticker_message_body_test.dart',
    sticker_message_body_test.main,
  );
  group(
    'feature/app/controller/frame_rate_boost_test.dart',
    frame_rate_boost_test.main,
  );
  group(
    'feature/media_stack/data/capture_media_test.dart',
    capture_media_test.main,
  );
  group('common/model/chat_id_test.dart', chat_id_test.main);
  group(
    'common/model/chat_message_markdown_test.dart',
    chat_message_markdown_test.main,
  );
  group(
    'feature/app/widget/app_without_lab_test.dart',
    app_without_lab_test.main,
  );
  group(
    'feature/lab/data/lab_composition_test.dart',
    lab_composition_test.main,
  );
  group('feature/lab/data/lab_net_test.dart', lab_net_test.main);
  group(
    'feature/lab/controller/lab_texture_host_test.dart',
    lab_texture_host_test.main,
  );
  group('feature/lab/data/pointer_tape_test.dart', pointer_tape_test.main);
  group(
    'feature/lab/controller/scroll_lab_glass_test.dart',
    scroll_lab_glass_test.main,
  );
  group(
    'feature/app/widget/mouse_back_button_test.dart',
    mouse_back_button_test.main,
  );
  group(
    'backend/fake/fixtures/animated_emoji_pack_test.dart',
    animated_emoji_pack_test.main,
  );
  group(
    'feature/message/model/message_body_context_test.dart',
    message_body_context_test.main,
  );
  group('common/model/chat_open_window_test.dart', chat_open_window_test.main);
  group(
    'feature/chat/data/chat_repository_test.dart',
    chat_repository_test.main,
  );
  group(
    'feature/chat/controller/chat_open_controller_test.dart',
    chat_open_controller_test.main,
  );
  group('feature/chat/controller/chat_reader_test.dart', chat_reader_test.main);
  group(
    'feature/chat/controller/chat_search_controller_test.dart',
    chat_search_controller_test.main,
  );
  group(
    'feature/chat/controller/chat_session_test.dart',
    chat_session_test.main,
  );
  group(
    'feature/chat/widget/chat_offline_sends_test.dart',
    chat_offline_sends_test.main,
  );
  group(
    'feature/chat/widget/chat_open_screen_test.dart',
    chat_open_screen_test.main,
  );
  group(
    'feature/chat/widget/chat_opening_chrome_test.dart',
    chat_opening_chrome_test.main,
  );
  group(
    'common/model/chat_body_markdown_test.dart',
    chat_body_markdown_test.main,
  );
  group(
    'feature/composer/widget/chat_composer_spec_test.dart',
    chat_composer_spec_test.main,
  );
  group('feature/chat/model/chat_copy_test.dart', chat_copy_test.main);
  group(
    'feature/chat/controller/chat_texture_warmer_test.dart',
    chat_texture_warmer_test.main,
  );
  group('common/content/packed_path_test.dart', packed_path_test.main);
  group(
    'feature/wallpaper/data/downloaded_pattern_test.dart',
    downloaded_pattern_test.main,
  );
  group(
    'feature/composer/controller/panel_playback_hold_test.dart',
    panel_playback_hold_test.main,
  );
  group(
    'feature/composer/controller/panel_texture_warmer_test.dart',
    panel_texture_warmer_test.main,
  );
  group(
    'backend/fake/fixtures/bundled_account_test.dart',
    bundled_account_test.main,
  );
  group(
    'backend/fake/fixtures/chat_data_source_bodies_test.dart',
    chat_data_source_bodies_test.main,
  );
  group(
    'feature/media_viewer/data/chat_media_history_test.dart',
    chat_media_history_test.main,
  );
  group(
    'feature/media_viewer/data/chat_wide_viewer_test.dart',
    chat_wide_viewer_test.main,
  );
  group(
    'feature/media_viewer/data/viewer_open_time_test.dart',
    viewer_open_time_test.main,
  );
  group(
    'feature/composer/controller/chat_draft_options_test.dart',
    chat_draft_options_test.main,
  );
  group(
    'feature/composer/data/draft_store_stored_test.dart',
    draft_store_stored_test.main,
  );
  group(
    'feature/app/widget/feedback_surface_test.dart',
    feedback_surface_test.main,
  );
  group(
    'feature/message/model/chat_received_link_preview_test.dart',
    chat_received_link_preview_test.main,
  );
  group(
    'feature/packs/data/joined_collection_source_test.dart',
    joined_collection_source_test.main,
  );
  group(
    'backend/supabase/backend_message_cache_test.dart',
    backend_message_cache_test.main,
  );
  group('feature/packs/data/account_packs_test.dart', account_packs_test.main);
  group(
    'backend/fake/fixtures/bundled_packs_test.dart',
    bundled_packs_test.main,
  );
  group(
    'feature/packs/data/lottie_sticker_pipeline_test.dart',
    lottie_sticker_pipeline_test.main,
  );
  group(
    'feature/message/widget/lottie_sticker_message_test.dart',
    lottie_sticker_message_test.main,
  );
  group(
    'backend/fake/fixtures/lottie_sticker_pack_test.dart',
    lottie_sticker_pack_test.main,
  );
  group(
    'backend/fake/fixtures/static_sticker_pack_test.dart',
    static_sticker_pack_test.main,
  );
  group(
    'backend/fake/fixtures/video_sticker_pack_test.dart',
    video_sticker_pack_test.main,
  );
  group(
    'feature/packs/data/static_sticker_pipeline_test.dart',
    static_sticker_pipeline_test.main,
  );
  group(
    'feature/message/widget/static_sticker_message_test.dart',
    static_sticker_message_test.main,
  );
  group(
    'feature/composer/widget/sticker_gif_pages_test.dart',
    sticker_gif_pages_test.main,
  );
  group(
    'feature/message/widget/video_sticker_message_test.dart',
    video_sticker_message_test.main,
  );
  group(
    'feature/chat/model/chat_messages_copy_format_test.dart',
    chat_messages_copy_format_test.main,
  );
  group(
    'feature/composer/controller/composer_keyboard_intent_host_test.dart',
    composer_keyboard_intent_host_test.main,
  );
  group(
    'feature/packs/data/corpus_sticker_pack_test.dart',
    corpus_sticker_pack_test.main,
  );
  group('feature/packs/data/giphy_client_test.dart', giphy_client_test.main);
  group('feature/packs/data/giphy_content_test.dart', giphy_content_test.main);
  group(
    'feature/packs/data/giphy_gif_source_test.dart',
    giphy_gif_source_test.main,
  );
  group('backend/account_chats_test.dart', account_chats_test.main);
  group('backend/account_commands_test.dart', account_commands_test.main);
  group('backend/account_library_test.dart', account_library_test.main);
  group('backend/account_messages_test.dart', account_messages_test.main);
  group('backend/backend_imports_test.dart', backend_imports_test.main);
  group('backend/backend_test.dart', backend_test.main);
  group('backend/fake/history_changes_test.dart', history_changes_test.main);
  group(
    'feature/composer/data/http_open_graph_resolver_test.dart',
    http_open_graph_resolver_test.main,
  );
  group(
    'feature/message/model/document_embed_test.dart',
    document_embed_test.main,
  );
  group(
    'feature/message/widget/emoji_message/emoji_chrome_test.dart',
    emoji_chrome_test.main,
  );
  group(
    'feature/message/widget/emoji_message/emoji_service_colors_test.dart',
    emoji_service_colors_test.main,
  );
  group(
    'feature/lab/controller/capabilities_switcher_test.dart',
    capabilities_switcher_test.main,
  );
  group(
    'feature/capabilities/controller/chat_capabilities_binding_test.dart',
    chat_capabilities_binding_test.main,
  );
  group(
    'feature/capabilities/controller/chat_panel_availability_test.dart',
    chat_panel_availability_test.main,
  );
  group(
    'feature/capabilities/controller/chat_protection_test.dart',
    chat_protection_test.main,
  );
  group(
    'feature/chat/widget/chat_header_screen_test.dart',
    chat_header_screen_test.main,
  );
  group('feature/message/model/large_emoji_test.dart', large_emoji_test.main);
  group(
    'feature/message/data/message_settings_test.dart',
    message_settings_test.main,
  );
  group(
    'feature/packs/data/deferred_library_view_test.dart',
    deferred_library_view_test.main,
  );
  group(
    'feature/packs/data/library_content_source_test.dart',
    library_content_source_test.main,
  );
  group('common/model/chat_bulletins_test.dart', chat_bulletins_test.main);
  group(
    'feature/packs/widget/chat_pack_sheets_test.dart',
    chat_pack_sheets_test.main,
  );
  group(
    'feature/packs/data/chat_pack_targets_test.dart',
    chat_pack_targets_test.main,
  );
  group('feature/packs/data/held_content_test.dart', held_content_test.main);
  group(
    'feature/packs/data/installed_packs_source_test.dart',
    installed_packs_source_test.main,
  );
  group(
    'feature/packs/data/shipped_packs_seed_test.dart',
    shipped_packs_seed_test.main,
  );
  group(
    'feature/message/model/link_activation_test.dart',
    link_activation_test.main,
  );
  group(
    'feature/message/data/spoiler_round_trip_test.dart',
    spoiler_round_trip_test.main,
  );
  group(
    'feature/media_stack/data/glyph_probe_wiring_test.dart',
    glyph_probe_wiring_test.main,
  );
  group(
    'feature/message/widget/emoji_message_golden_test.dart',
    emoji_message_golden_test.main,
  );
  group(
    'feature/message_menu/widget/emoji_message_menu_golden_test.dart',
    emoji_message_menu_golden_test.main,
  );
  group(
    'feature/message/widget/message_widgets_golden_test.dart',
    widgets_golden_test.main,
  );
  group(
    'common/util/mapped_value_listenable_test.dart',
    mapped_value_listenable_test.main,
  );
  group(
    'panel_perf/acceptance_runner_test.dart',
    panel_perf_acceptance_runner_test.main,
  );
  group('panel_perf/acceptance_test.dart', panel_perf_acceptance_test.main);
  group(
    'panel_perf/frame_metrics_test.dart',
    panel_perf_frame_metrics_test.main,
  );
  group('panel_perf/report_test.dart', panel_perf_report_test.main);
  group(
    'feature/app/controller/pre_ime_back_native_test.dart',
    pre_ime_back_native_test.main,
  );
  group(
    'backend/supabase/chat_history_remote_supabase_test.dart',
    chat_history_remote_supabase_test.main,
  );
  group(
    'feature/app/widget/chat_width_theme_test.dart',
    chat_width_theme_test.main,
  );
  group(
    'feature/message/widget/message_bubble_test.dart',
    message_bubble_test.main,
  );
  group(
    'feature/message/widget/message_markdown_theme_test.dart',
    markdown_theme_test.main,
  );
  group(
    'feature/message/widget/body_prefill_test.dart',
    body_prefill_test.main,
  );
  group(
    'feature/message/widget/cached_label_test.dart',
    cached_label_test.main,
  );
  group(
    'feature/composer/widget/chat_composer_menu_test.dart',
    chat_composer_menu_test.main,
  );
  group(
    'feature/composer/widget/chat_composer_paste_toast_test.dart',
    chat_composer_paste_toast_test.main,
  );
  group(
    'feature/composer/widget/chat_composer_queries_test.dart',
    chat_composer_queries_test.main,
  );
  group(
    'feature/composer/widget/chat_composer_send_test.dart',
    chat_composer_send_test.main,
  );
  group(
    'feature/composer/widget/chat_composer_shortcuts_test.dart',
    chat_composer_shortcuts_test.main,
  );
  group(
    'feature/composer/controller/chat_drafts_test.dart',
    chat_drafts_test.main,
  );
  group(
    'feature/chat/widget/chat_edit_focus_screen_test.dart',
    chat_edit_focus_screen_test.main,
  );
  group(
    'feature/composer/controller/chat_edit_focus_test.dart',
    chat_edit_focus_test.main,
  );
  group(
    'feature/composer/controller/mention_suggestions_controller_test.dart',
    mention_suggestions_controller_test.main,
  );
  group(
    'feature/composer/controller/pasted_mentions_test.dart',
    pasted_mentions_test.main,
  );
  group(
    'feature/composer/controller/composer_session_seams_test.dart',
    composer_session_seams_test.main,
  );
  group(
    'feature/composer/controller/composer_session_test.dart',
    composer_session_test.main,
  );
  group(
    'feature/composer/controller/chat_input_wire_test.dart',
    chat_input_wire_test.main,
  );
  group(
    'feature/composer/widget/chat_draft_preview_bubble_test.dart',
    chat_draft_preview_bubble_test.main,
  );
  group(
    'feature/composer/controller/chat_link_preview_test.dart',
    chat_link_preview_test.main,
  );
  group(
    'feature/chat/controller/chat_open_at_last_read_test.dart',
    chat_open_at_last_read_test.main,
  );
  group(
    'feature/chat/widget/chat_scroll_to_bottom_button_test.dart',
    chat_scroll_to_bottom_button_test.main,
  );
  group(
    'feature/chat/widget/chat_selection_test.dart',
    chat_selection_test.main,
  );
  group(
    'feature/message_menu/widget/emoji_message_menu_test.dart',
    emoji_message_menu_test.main,
  );
  group('feature/chat/widget/copy_feedback_test.dart', copy_feedback_test.main);
  group(
    'feature/message/widget/emoji_message_test.dart',
    emoji_message_test.main,
  );
  group(
    'feature/media_viewer/data/chat_media_viewer_test.dart',
    chat_media_viewer_test.main,
  );
  group(
    'feature/message/widget/media_bubble_test.dart',
    media_bubble_test.main,
  );
  group(
    'feature/message/widget/link_preview_card_containment_test.dart',
    link_preview_card_containment_test.main,
  );
  group(
    'feature/message/widget/link_preview_row_width_test.dart',
    link_preview_row_width_test.main,
  );
  group(
    'feature/message/widget/media_containment_test.dart',
    media_containment_test.main,
  );
  group(
    'feature/message/widget/media_time_pill_test.dart',
    media_time_pill_test.main,
  );
  group(
    'feature/message/widget/message_bubble_bodies_test.dart',
    message_bubble_bodies_test.main,
  );
  group(
    'feature/message/widget/message_bubble_edit_transition_test.dart',
    message_bubble_edit_transition_test.main,
  );
  group(
    'feature/message/widget/message_bubble_markdown_registration_test.dart',
    message_bubble_markdown_registration_test.main,
  );
  group(
    'feature/chat/widget/desktop_copy_shortcut_test.dart',
    desktop_copy_shortcut_test.main,
  );
  group(
    'feature/chat/widget/desktop_key_focus_test.dart',
    desktop_key_focus_test.main,
  );
  group(
    'feature/message/widget/emoji_selection_clear_test.dart',
    emoji_selection_clear_test.main,
  );
  group('feature/app/widget/glyph_warmup_test.dart', glyph_warmup_test.main);
  group(
    'feature/message_menu/widget/message_contains_emoji_button_test.dart',
    message_contains_emoji_button_test.main,
  );
  group(
    'feature/message_menu/controller/message_menu_session_album_item_test.dart',
    message_menu_session_album_item_test.main,
  );
  group(
    'feature/message_menu/model/message_menu_media_test.dart',
    message_menu_media_test.main,
  );
  group(
    'feature/message_menu/controller/message_menu_session_offer_test.dart',
    message_menu_session_offer_test.main,
  );
  group(
    'feature/message_menu/controller/message_menu_session_test.dart',
    message_menu_session_test.main,
  );
  group(
    'feature/message/widget/message_row_frame_test.dart',
    message_row_frame_test.main,
  );
  group('feature/message/widget/round_row_test.dart', round_row_test.main);
  group(
    'feature/message/widget/selection_shift_test.dart',
    selection_shift_test.main,
  );
  group(
    'feature/message/widget/seek_page_swipe_test.dart',
    seek_page_swipe_test.main,
  );
  group(
    'feature/composer/widget/link_url_dialog_test.dart',
    link_url_dialog_test.main,
  );
  group(
    'feature/settings/widget/notes_dialog_test.dart',
    notes_dialog_test.main,
  );
  group(
    'feature/composer/widget/panel_keeps_composer_focus_test.dart',
    panel_keeps_composer_focus_test.main,
  );
  group(
    'feature/composer/widget/panel_scroll_keys_test.dart',
    panel_scroll_keys_test.main,
  );
  group(
    'feature/composer/widget/panel_menu_holds_popup_test.dart',
    panel_menu_holds_popup_test.main,
  );
  group(
    'feature/message/widget/status_click_test.dart',
    status_click_test.main,
  );
  group(
    'feature/chat/controller/unread_boundary_background_test.dart',
    unread_boundary_background_test.main,
  );
  group(
    'feature/chat/widget/unread_separator_test.dart',
    unread_separator_test.main,
  );
  group(
    'feature/chat/widget/chat_screen_bodies_test.dart',
    chat_screen_bodies_test.main,
  );
  group(
    'feature/chat/widget/chat_screen_media_test.dart',
    chat_screen_media_test.main,
  );
  group(
    'feature/chat/widget/chat_screen_source_test.dart',
    chat_screen_source_test.main,
  );
  group(
    'feature/composer/controller/chat_caption_dock_test.dart',
    chat_caption_dock_test.main,
  );
  group(
    'feature/composer/controller/chat_attach_back_test.dart',
    chat_attach_back_test.main,
  );
  group(
    'feature/composer/controller/chat_attach_spam_test.dart',
    chat_attach_spam_test.main,
  );
  group(
    'feature/composer/controller/chat_attach_ownership_test.dart',
    chat_attach_ownership_test.main,
  );
  group('common/l10n/app_language_test.dart', app_language_test.main);
  group('common/l10n/arb_keys_test.dart', arb_keys_test.main);
  group(
    'feature/app/widget/app_language_switch_test.dart',
    app_language_switch_test.main,
  );
  group(
    'common/l10n/chrome_strings_l10n_test.dart',
    chrome_strings_l10n_test.main,
  );
  group('common/l10n/no_text_literals_test.dart', no_text_literals_test.main);
  group('common/theme/app_theme_test.dart', app_theme_test.main);
  group('common/theme/colour_literals_test.dart', colour_literals_test.main);
  group(
    'feature/message/model/message_tokens_test.dart',
    message_tokens_test.main,
  );
  group(
    'feature/message/widget/message_tokens_scope_test.dart',
    message_tokens_scope_test.main,
  );
  group(
    'feature/chat_list/controller/chat_folders_controller_test.dart',
    chat_folders_controller_test.main,
  );
  group(
    'feature/chat_list/widget/chat_folders_page_test.dart',
    chat_folders_page_test.main,
  );
  group(
    'feature/contacts/controller/contacts_controller_test.dart',
    contacts_controller_test.main,
  );
  group(
    'feature/contacts/widget/contacts_page_test.dart',
    contacts_page_test.main,
  );
  group(
    'feature/notifications/controller/notification_access_controller_test.dart',
    notification_access_controller_test.main,
  );
  group(
    'feature/settings/controller/cache_clear_controller_test.dart',
    cache_clear_controller_test.main,
  );
  group(
    'feature/settings/widget/settings_page_test.dart',
    settings_page_test.main,
  );
  group('backend/fake/chat_server_link_test.dart', chat_server_link_test.main);
  group('feature/lab/data/network_cut_test.dart', network_cut_test.main);
  group('feature/packs/data/known_content_test.dart', known_content_test.main);
  group('backend/supabase/legacy_senders_test.dart', legacy_senders_test.main);
  group('feature/feature_layers_test.dart', feature_layers_test.main);
  group('common/widget/app_text_button_test.dart', app_text_button_test.main);
  group('common/model/chat_rights_test.dart', chat_rights_test.main);
  group(
    'feature/account/controller/account_chat_facts_test.dart',
    account_chat_facts_test.main,
  );
  group(
    'feature/account/controller/account_chat_rights_test.dart',
    account_chat_rights_test.main,
  );
  group(
    'feature/chat/widget/chat_facts_screen_test.dart',
    chat_facts_screen_test.main,
  );
  group(
    'feature/chat/widget/chat_rights_push_screen_test.dart',
    chat_rights_push_screen_test.main,
  );
  group('common/model/chat_kind_test.dart', chat_kind_test.main);
  group(
    'feature/chat_list/widget/chat_list_drop_screen_test.dart',
    chat_list_drop_screen_test.main,
  );
  group(
    'feature/composer/model/chat_drop_zones_test.dart',
    chat_drop_zones_test.main,
  );
  group(
    'feature/composer/widget/chat_box_album_test.dart',
    chat_box_album_test.main,
  );
  group(
    'feature/media_editor/controller/chat_attach_edit_test.dart',
    chat_attach_edit_test.main,
  );
  group(
    'feature/media_editor/controller/chat_media_edit_test.dart',
    chat_media_edit_test.main,
  );
  group(
    'feature/media_editor/controller/editor_content_test.dart',
    editor_content_test.main,
  );
  group(
    'feature/media_editor/data/app_pictures_test.dart',
    app_pictures_test.main,
  );
  group(
    'feature/media_editor/data/attach_edits_test.dart',
    attach_edits_test.main,
  );
  group('feature/media_editor/data/kept_edits_test.dart', kept_edits_test.main);
  group(
    'feature/media_editor/data/moving_content_test.dart',
    moving_content_test.main,
  );
  group(
    'feature/media_editor/model/editor_typefaces_test.dart',
    editor_typefaces_test.main,
  );
  group(
    'feature/media_editor/widget/app_editor_skin_test.dart',
    app_editor_skin_test.main,
  );
  group(
    'feature/media_editor/widget/chat_edit_picture_test.dart',
    chat_edit_picture_test.main,
  );
  group(
    'feature/media_editor/widget/chat_media_edit_screen_test.dart',
    chat_media_edit_screen_test.main,
  );
  group(
    'feature/media_editor/widget/editor_emoji_panel_test.dart',
    editor_emoji_panel_test.main,
  );
  group(
    'feature/outbox/controller/edited_photo_send_test.dart',
    edited_photo_send_test.main,
  );
  group(
    'feature/outbox/controller/edited_video_send_test.dart',
    edited_video_send_test.main,
  );
  group(
    'feature/outbox/controller/lost_photo_edit_test.dart',
    lost_photo_edit_test.main,
  );
  group(
    'feature/outbox/controller/lost_video_edit_test.dart',
    lost_video_edit_test.main,
  );
  group(
    'feature/outbox/controller/outbox_media_edits_test.dart',
    outbox_media_edits_test.main,
  );
  group('feature/outbox/controller/work_files_test.dart', work_files_test.main);
  group('feature/outbox/data/send_progress_test.dart', send_progress_test.main);
  group('feature/outbox/data/sent_files_test.dart', sent_files_test.main);
  group('backend/fake/reaction_peers_test.dart', reaction_peers_test.main);
  group('backend/fake/reactors_source_test.dart', reactors_source_test.main);
  group(
    'backend/supabase/backend_reactions_test.dart',
    backend_reactions_test.main,
  );
  group(
    'common/content/app_reaction_set_test.dart',
    app_reaction_set_test.main,
  );
  group(
    'common/util/server_return_watch_test.dart',
    server_return_watch_test.main,
  );
  group(
    'common/util/soft_keyboard_extent_test.dart',
    soft_keyboard_extent_test.main,
  );
  group(
    'feature/chat/widget/chat_overlay_back_test.dart',
    chat_overlay_back_test.main,
  );
  group(
    'feature/chat/widget/chat_page_gestures_test.dart',
    chat_page_gestures_test.main,
  );
  group(
    'feature/chat_list/widget/chat_unread_reactions_test.dart',
    chat_unread_reactions_test.main,
  );
  group(
    'feature/lab/widget/reaction_debug_sheet_test.dart',
    reaction_debug_sheet_test.main,
  );
  group(
    'feature/message/widget/message_reaction_chips_test.dart',
    message_reaction_chips_test.main,
  );
  group(
    'feature/message/widget/message_reaction_table_test.dart',
    message_reaction_table_test.main,
  );
  group(
    'feature/message_menu/widget/message_reaction_picker_test.dart',
    message_reaction_picker_test.main,
  );
  group(
    'feature/outbox/controller/message_reactions_test.dart',
    message_reactions_test.main,
  );
  group(
    'feature/speech/data/last_heard_language_stored_test.dart',
    last_heard_language_stored_test.main,
  );
  group(
    'feature/speech/data/likely_languages_test.dart',
    likely_languages_test.main,
  );
  group(
    'feature/speech/widget/chat_live_text_test.dart',
    chat_live_text_test.main,
  );
  group(
    'feature/composer/model/spoken_insertion_test.dart',
    spoken_insertion_test.main,
  );
  group(
    'feature/audio/controller/recording_speech_test.dart',
    recording_speech_test.main,
  );
  group('feature/speech/controller/app_speech_test.dart', app_speech_test.main);
  group(
    'feature/speech/data/speech_models_start_test.dart',
    speech_models_start_test.main,
  );
  group(
    'feature/speech/widget/chat_speech_settings_test.dart',
    chat_speech_settings_test.main,
  );
  group(
    'feature/settings/widget/quick_reaction_settings_test.dart',
    quick_reaction_settings_test.main,
  );
  group('feature/audio/controller/app_audio_test.dart', app_audio_test.main);
  group(
    'feature/audio/data/audio_composition_test.dart',
    audio_composition_test.main,
  );
  group(
    'feature/audio/data/chrome_cue_sink_samples_test.dart',
    chrome_cue_sink_samples_test.main,
  );
  group('feature/audio/data/cue_settings_test.dart', cue_settings_test.main);
  group(
    'feature/audio/widget/cue_settings_section_test.dart',
    cue_settings_section_test.main,
  );
  group('feature/audio/widget/chat_sounds_test.dart', chat_sounds_test.main);
  group(
    'feature/audio/widget/list_sound_bar_test.dart',
    list_sound_bar_test.main,
  );
  group(
    'backend/fake/fixtures/seed_audio_messages_test.dart',
    seed_audio_messages_test.main,
  );
  group(
    'feature/audio/controller/app_playback_test.dart',
    app_playback_test.main,
  );
  group(
    'feature/audio/data/message_sound_files_test.dart',
    message_sound_files_test.main,
  );
  group(
    'feature/audio/data/playback_composition_test.dart',
    playback_composition_test.main,
  );
  group(
    'feature/audio/data/player_backend_on_demand_test.dart',
    player_backend_on_demand_test.main,
  );
  group('feature/audio/data/record_takes_test.dart', record_takes_test.main);
  group(
    'feature/audio/widget/chat_recording_test.dart',
    chat_recording_test.main,
  );
  group(
    'feature/audio/widget/chat_round_landing_test.dart',
    chat_round_landing_test.main,
  );
  group(
    'feature/audio/widget/chat_send_flight_test.dart',
    chat_send_flight_test.main,
  );
  group('feature/audio/data/spent_content_test.dart', spent_content_test.main);
  group(
    'feature/audio/data/voice_needs_whole_test.dart',
    voice_needs_whole_test.main,
  );
  group('feature/audio/model/chat_moments_test.dart', chat_moments_test.main);
  group(
    'feature/audio/widget/chat_once_handover_test.dart',
    chat_once_handover_test.main,
  );
  group(
    'feature/audio/widget/chat_once_menu_test.dart',
    chat_once_menu_test.main,
  );
  group(
    'feature/audio/widget/chat_once_own_test.dart',
    chat_once_own_test.main,
  );
  group(
    'feature/audio/widget/chat_once_picture_test.dart',
    chat_once_picture_test.main,
  );
  group(
    'feature/audio/widget/chat_once_return_test.dart',
    chat_once_return_test.main,
  );
  group(
    'feature/audio/widget/chat_once_round_test.dart',
    chat_once_round_test.main,
  );
  group('feature/audio/widget/chat_once_test.dart', chat_once_test.main);
  group(
    'feature/audio/widget/chat_once_video_test.dart',
    chat_once_video_test.main,
  );
  group('backend/fake/chat_server_seed_test.dart', chat_server_seed_test.main);
  group('backend/account_reactions_test.dart', account_reactions_test.main);
  group(
    'feature/message/controller/available_reactions_controller_test.dart',
    available_reactions_controller_test.main,
  );
  group(
    'feature/message/data/available_reactions_setting_test.dart',
    available_reactions_setting_test.main,
  );
  group(
    'feature/message/data/quick_reaction_setting_test.dart',
    quick_reaction_setting_test.main,
  );
  group(
    'feature/message/widget/message_reaction_answer_test.dart',
    message_reaction_answer_test.main,
  );
  group('feature/packs/data/library_files_test.dart', library_files_test.main);
  group(
    'feature/media_save/data/library_file_save_test.dart',
    library_file_save_test.main,
  );
  group(
    'backend/supabase/account_library_supabase_test.dart',
    account_library_supabase_test.main,
  );
  group(
    'backend/supabase/backend_library_adapter_test.dart',
    backend_library_adapter_test.main,
  );
  group(
    'backend/supabase/dto/backend_library_dto_test.dart',
    backend_library_dto_test.main,
  );
  group('backend/supabase/library_seed_test.dart', library_seed_test.main);
  group(
    'feature/message/widget/document_drawing_test.dart',
    document_drawing_test.main,
  );
  group(
    'backend/supabase/notify_settings_server_supabase_test.dart',
    notify_settings_server_supabase_test.main,
  );
  group(
    'feature/notifications/data/notification_settings_server_test.dart',
    notification_settings_server_test.main,
  );
  group(
    'feature/chat/widget/chat_history_server_test.dart',
    chat_history_server_test.main,
  );
  group(
    'feature/message_menu/widget/message_reactors_server_test.dart',
    message_reactors_server_test.main,
  );
  group('backend/feed/sync_source_feed_test.dart', sync_source_feed_test.main);
  group(
    'backend/feed/account_without_a_log_test.dart',
    account_without_a_log_test.main,
  );
  group(
    'common/storage/chat_message_cache_codec_test.dart',
    chat_message_cache_codec_test.main,
  );
  group(
    'backend/opened_content_server_test.dart',
    opened_content_server_test.main,
  );
  group(
    'feature/audio/data/opened_content_report_test.dart',
    opened_content_report_test.main,
  );
  group('feature/audio/widget/chat_ear_test.dart', chat_ear_test.main);
  group(
    'feature/audio/platform/ear_volume_android_test.dart',
    ear_volume_android_test.main,
  );
  group('feature/audio/widget/chat_opened_test.dart', chat_opened_test.main);
  group(
    'feature/audio/widget/chat_paused_seek_test.dart',
    chat_paused_seek_test.main,
  );
  group('feature/audio/data/sound_ports_test.dart', sound_ports_test.main);
  group('platform/host_declarations_test.dart', host_declarations_test.main);
  group(
    'feature/audio/widget/chat_record_keyboard_test.dart',
    chat_record_keyboard_test.main,
  );
  group(
    'feature/audio/widget/chat_record_veil_test.dart',
    chat_record_veil_test.main,
  );
  group('common/platform/screen_light_test.dart', screen_light_test.main);
  group('common/platform/secure_window_test.dart', secure_window_test.main);
  group(
    'feature/audio/data/view_once_device_platform_test.dart',
    view_once_device_platform_test.main,
  );
  group(
    'feature/audio/data/tone_catalog_device_test.dart',
    tone_catalog_device_test.main,
  );
  group('feature/audio/data/tone_length_test.dart', tone_length_test.main);
  group(
    'feature/audio/platform/system_tones_android_test.dart',
    system_tones_android_test.main,
  );
  group(
    'feature/audio/platform/tone_files_vm_test.dart',
    tone_files_vm_test.main,
  );
  group(
    'feature/audio/platform/quiet_modes_system_test.dart',
    quiet_modes_system_test.main,
  );
  group(
    'feature/audio/controller/notice_sounds_test.dart',
    notice_sounds_test.main,
  );
  group(
    'feature/audio/data/notice_previews_test.dart',
    notice_previews_test.main,
  );
  group('feature/audio/data/tone_picking_test.dart', tone_picking_test.main);
  group(
    'feature/notifications/widget/notice_sound_row_test.dart',
    notice_sound_row_test.main,
  );
  group(
    'feature/chat/widget/chat_sound_menu_test.dart',
    chat_sound_menu_test.main,
  );
  group(
    'feature/chat/widget/chat_save_tone_test.dart',
    chat_save_tone_test.main,
  );
  group(
    'feature/audio/data/last_round_camera_test.dart',
    last_round_camera_test.main,
  );
  group(
    'feature/audio/data/message_sound_bytes_test.dart',
    message_sound_bytes_test.main,
  );
  group(
    'feature/message_menu/controller/message_menu_save_tone_test.dart',
    message_menu_save_tone_test.main,
  );
  group(
    'feature/audio/data/clip_recogniser_deepgram_test.dart',
    clip_recogniser_deepgram_test.main,
  );
  group(
    'feature/audio/data/kept_transcripts_test.dart',
    kept_transcripts_test.main,
  );
  group(
    'feature/audio/controller/app_transcription_test.dart',
    app_transcription_test.main,
  );
  group(
    'feature/audio/widget/chat_transcripts_test.dart',
    chat_transcripts_test.main,
  );
  group(
    'feature/audio/widget/chat_transcript_time_test.dart',
    chat_transcript_time_test.main,
  );
  group(
    'feature/speech/data/device_speech_engine_test.dart',
    device_speech_engine_test.main,
  );
}
