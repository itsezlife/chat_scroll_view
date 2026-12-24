/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:flutter_test/flutter_test.dart';

import 'app/app_binding_test.dart' as app_binding_test;
import 'app/app_chrome_text_test.dart' as app_chrome_text_test;
import 'app/app_platform_policy_test.dart' as app_platform_policy_test;
import 'app/app_surface_keyboard_test.dart' as app_surface_keyboard_test;
import 'app/cache_directory_test.dart' as cache_directory_test;
import 'app/demo_editor_skin_test.dart' as app_demo_editor_skin_test;
import 'app/demo_media_loading_style_test.dart'
    as demo_media_loading_style_test;
import 'app/drift_web_assets_test.dart' as drift_web_assets_test;
import 'app/lottie_playback_cache_test.dart' as lottie_playback_cache_test;
import 'app/lottie_playback_pixel_test.dart' as lottie_playback_pixel_test;
import 'app/lottie_playback_test.dart' as lottie_playback_test;
import 'app/notification_prompt_gate_test.dart'
    as notification_prompt_gate_test;
import 'app/notification_prompt_test.dart' as notification_prompt_test;
import 'app/overlay_pause_observer_test.dart' as overlay_pause_observer_test;
import 'app/scrolling_surfaces_test.dart' as scrolling_surfaces_test;
import 'app/system_reduced_motion_test.dart' as system_reduced_motion_test;
import 'app/video_playback_pixel_test.dart' as video_playback_pixel_test;
import 'app/video_playback_test.dart' as video_playback_test;
import 'backend_chat_data_source_test.dart' as backend_chat_data_source_test;
import 'chat_center_band_store_test.dart' as chat_center_band_store_test;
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
import 'chat_viewport_insets_test.dart' as chat_viewport_insets_test;
import 'common/capture_media_test.dart' as capture_media_test;
import 'common/chat_kind_test.dart' as chat_kind_test;
import 'common/chat_message_markdown_test.dart' as chat_message_markdown_test;
import 'common/database/database_test.dart' as app_database_test;
import 'common/lab_net_test.dart' as lab_net_test;
import 'common/lab_texture_host_test.dart' as lab_texture_host_test;
import 'common/mouse_back_button_test.dart' as mouse_back_button_test;
import 'common/pointer_tape_test.dart' as pointer_tape_test;
import 'common/russian_plural_test.dart' as russian_plural_test;
import 'common/scroll_lab_glass_test.dart' as scroll_lab_glass_test;
import 'common/widgets/example_sheet_test.dart' as example_sheet_test;
import 'drift/app/migration_test.dart' as app_database_migration_test;
import 'feature/initialization/app_migrator_test.dart' as app_migrator_test;
import 'feature/initialization/error_log_test.dart' as error_log_test;
import 'feature/initialization/initialization_test.dart' as boot_test;
import 'feature/initialization/initialize_dependencies_test.dart'
    as initialize_dependencies_test;
import 'feature/initialization/listener_errors_test.dart'
    as listener_errors_test;
import 'features/chat/animated_emoji_pack_test.dart'
    as animated_emoji_pack_test;
import 'features/chat/backend_message_cache_test.dart'
    as backend_message_cache_test;
import 'features/chat/bundled_packs_test.dart' as bundled_packs_test;
import 'features/chat/capabilities/capabilities_switcher_test.dart'
    as capabilities_switcher_test;
import 'features/chat/capabilities/chat_capabilities_host_test.dart'
    as chat_capabilities_host_test;
import 'features/chat/capabilities/chat_panel_availability_test.dart'
    as chat_panel_availability_test;
import 'features/chat/capabilities/chat_protection_host_test.dart'
    as chat_protection_host_test;
import 'features/chat/chat_attach_back_test.dart' as chat_attach_back_test;
import 'features/chat/chat_attach_messages_test.dart'
    as chat_attach_messages_test;
import 'features/chat/chat_attach_ownership_test.dart'
    as chat_attach_ownership_test;
import 'features/chat/chat_attach_spam_test.dart' as chat_attach_spam_test;
import 'features/chat/chat_back_policy_test.dart' as chat_back_policy_test;
import 'features/chat/chat_body_host_test.dart' as chat_body_host_test;
import 'features/chat/chat_body_markdown_test.dart' as chat_body_markdown_test;
import 'features/chat/chat_box_album_test.dart' as chat_box_album_test;
import 'features/chat/chat_bulletins_test.dart' as chat_bulletins_test;
import 'features/chat/chat_caption_dock_test.dart' as chat_caption_dock_test;
import 'features/chat/chat_composer_spec_test.dart' as chat_composer_spec_test;
import 'features/chat/chat_copy_test.dart' as chat_copy_test;
import 'features/chat/chat_data_source_bodies_test.dart'
    as chat_data_source_bodies_test;
import 'features/chat/chat_draft_options_test.dart' as chat_draft_options_test;
import 'features/chat/chat_draft_store_test.dart' as chat_draft_store_test;
import 'features/chat/chat_drop_zones_test.dart' as chat_drop_zones_test;
import 'features/chat/chat_header_screen_test.dart' as chat_header_screen_test;
import 'features/chat/chat_message_preview_test.dart'
    as chat_message_preview_test;
import 'features/chat/chat_messages_copy_format_test.dart'
    as chat_messages_copy_format_test;
import 'features/chat/chat_open_window_test.dart' as chat_open_window_test;
import 'features/chat/chat_pack_sheets_test.dart' as chat_pack_sheets_test;
import 'features/chat/chat_pack_targets_test.dart' as chat_pack_targets_test;
import 'features/chat/chat_reading_position_test.dart'
    as chat_reading_position_test;
import 'features/chat/chat_received_link_preview_test.dart'
    as chat_received_link_preview_test;
import 'features/chat/chat_texture_warmer_test.dart'
    as chat_texture_warmer_test;
import 'features/chat/composer_keyboard_intent_host_test.dart'
    as composer_keyboard_intent_host_test;
import 'features/chat/corpus_sticker_pack_test.dart'
    as corpus_sticker_pack_test;
import 'features/chat/debug/chat_debug_sheet_test.dart'
    as chat_debug_sheet_test;
import 'features/chat/deferred_library_view_test.dart'
    as deferred_library_view_test;
import 'features/chat/demo_video_sources_test.dart' as demo_video_sources_test;
import 'features/chat/document_embed_test.dart' as document_embed_test;
import 'features/chat/edit/attach_edits_test.dart' as edit_attach_edits_test;
import 'features/chat/edit/chat_attach_edit_test.dart'
    as edit_chat_attach_edit_test;
import 'features/chat/edit/chat_media_edit_screen_test.dart'
    as edit_chat_media_edit_screen_test;
import 'features/chat/edit/chat_media_edit_test.dart'
    as edit_chat_media_edit_test;
import 'features/chat/edit/demo_pictures_test.dart' as edit_demo_pictures_test;
import 'features/chat/edit/editor_content_test.dart'
    as edit_editor_content_test;
import 'features/chat/edit/editor_emoji_panel_test.dart'
    as edit_editor_emoji_panel_test;
import 'features/chat/edit/kept_edits_test.dart' as edit_kept_edits_test;
import 'features/chat/edit/moving_content_test.dart'
    as edit_moving_content_test;
import 'features/chat/emoji_chrome_test.dart' as emoji_chrome_test;
import 'features/chat/emoji_service_colors_test.dart'
    as emoji_service_colors_test;
import 'features/chat/feedback_surface_test.dart' as feedback_surface_test;
import 'features/chat/files/chat_file_actions_test.dart'
    as files_chat_file_actions_test;
import 'features/chat/giphy_client_test.dart' as giphy_client_test;
import 'features/chat/giphy_content_test.dart' as giphy_content_test;
import 'features/chat/giphy_gif_source_test.dart' as giphy_gif_source_test;
import 'features/chat/history_changes_test.dart' as history_changes_test;
import 'features/chat/http_open_graph_resolver_test.dart'
    as http_open_graph_resolver_test;
import 'features/chat/installed_packs_source_test.dart'
    as installed_packs_source_test;
import 'features/chat/joined_collection_source_test.dart'
    as joined_collection_source_test;
import 'features/chat/large_emoji_test.dart' as large_emoji_test;
import 'features/chat/library_content_source_test.dart'
    as library_content_source_test;
import 'features/chat/link_activation_test.dart' as link_activation_test;
import 'features/chat/lottie_sticker_pack_test.dart'
    as lottie_sticker_pack_test;
import 'features/chat/lottie_sticker_pipeline_test.dart'
    as lottie_sticker_pipeline_test;
import 'features/chat/media_viewer/chat_media_history_test.dart'
    as media_viewer_chat_media_history_test;
import 'features/chat/media_viewer/chat_wide_viewer_test.dart'
    as media_viewer_chat_wide_viewer_test;
import 'features/chat/media_viewer/viewer_open_time_test.dart'
    as media_viewer_viewer_open_time_test;
import 'features/chat/menu_padding_sites_test.dart' as menu_padding_sites_test;
import 'features/chat/message_corner_setting_test.dart'
    as message_corner_setting_test;
import 'features/chat/message_editability_test.dart'
    as message_editability_test;
import 'features/chat/outbox/backend_outbox_test.dart'
    as outbox_backend_outbox_test;
import 'features/chat/outbox/bulk_media_send_test.dart'
    as outbox_bulk_media_send_test;
import 'features/chat/outbox/chat_outbox_screen_test.dart'
    as outbox_chat_outbox_screen_test;
import 'features/chat/outbox/demo_action_log_test.dart'
    as outbox_demo_action_log_test;
import 'features/chat/outbox/demo_chat_server_test.dart'
    as outbox_demo_chat_server_test;
import 'features/chat/outbox/demo_connection_test.dart'
    as outbox_demo_connection_test;
import 'features/chat/outbox/demo_delivery_test.dart'
    as outbox_demo_delivery_test;
import 'features/chat/outbox/demo_held_answer_test.dart'
    as outbox_demo_held_answer_test;
import 'features/chat/outbox/demo_local_id_store_test.dart'
    as outbox_demo_local_id_store_test;
import 'features/chat/outbox/demo_media_edits_test.dart'
    as outbox_demo_media_edits_test;
import 'features/chat/outbox/demo_outbox_eviction_test.dart'
    as outbox_demo_outbox_eviction_test;
import 'features/chat/outbox/demo_outbox_test.dart' as outbox_demo_outbox_test;
import 'features/chat/outbox/demo_outgoing_media_test.dart'
    as outbox_demo_outgoing_media_test;
import 'features/chat/outbox/demo_outgoing_payload_test.dart'
    as outbox_demo_outgoing_payload_test;
import 'features/chat/outbox/demo_outgoing_time_test.dart'
    as outbox_demo_outgoing_time_test;
import 'features/chat/outbox/demo_pending_edits_test.dart'
    as outbox_demo_pending_edits_test;
import 'features/chat/outbox/demo_send_progress_test.dart'
    as outbox_demo_send_progress_test;
import 'features/chat/outbox/demo_sent_files_test.dart'
    as outbox_demo_sent_files_test;
import 'features/chat/outbox/demo_server_script_sheet_test.dart'
    as outbox_demo_server_script_sheet_test;
import 'features/chat/outbox/demo_status_motion_test.dart'
    as outbox_demo_status_motion_test;
import 'features/chat/outbox/demo_transfers_test.dart'
    as outbox_demo_transfers_test;
import 'features/chat/outbox/demo_upload_transport_test.dart'
    as outbox_demo_upload_transport_test;
import 'features/chat/outbox/demo_work_files_test.dart'
    as outbox_demo_work_files_test;
import 'features/chat/outbox/edited_photo_send_test.dart'
    as outbox_edited_photo_send_test;
import 'features/chat/outbox/edited_video_send_test.dart'
    as outbox_edited_video_send_test;
import 'features/chat/outbox/failed_badge_style_test.dart'
    as outbox_failed_badge_style_test;
import 'features/chat/outbox/failed_meta_row_test.dart'
    as outbox_failed_meta_row_test;
import 'features/chat/outbox/library_upload_reuse_test.dart'
    as outbox_library_upload_reuse_test;
import 'features/chat/outbox/lost_photo_edit_test.dart'
    as outbox_lost_photo_edit_test;
import 'features/chat/outbox/lost_video_edit_test.dart'
    as outbox_lost_video_edit_test;
import 'features/chat/outbox/media_send_test.dart' as outbox_media_send_test;
import 'features/chat/outbox/outbox_debug_actions_test.dart'
    as outbox_outbox_debug_actions_test;
import 'features/chat/outbox/outbox_debug_panel_test.dart'
    as outbox_outbox_debug_panel_test;
import 'features/chat/outbox/outbox_restart_test.dart'
    as outbox_outbox_restart_test;
import 'features/chat/outbox/outgoing_album_fill_test.dart'
    as outbox_outgoing_album_fill_test;
import 'features/chat/outbox/outgoing_badge_rtl_test.dart'
    as outbox_outgoing_badge_rtl_test;
import 'features/chat/outbox/outgoing_media_bubble_test.dart'
    as outbox_outgoing_media_bubble_test;
import 'features/chat/outbox/outgoing_picture_test.dart'
    as outbox_outgoing_picture_test;
import 'features/chat/outbox/outgoing_row_appearance_test.dart'
    as outbox_outgoing_row_appearance_test;
import 'features/chat/outbox/outgoing_status_screen_test.dart'
    as outbox_outgoing_status_screen_test;
import 'features/chat/outbox/send_order_test.dart' as outbox_send_order_test;
import 'features/chat/outbox/sending_item_menu_test.dart'
    as outbox_sending_item_menu_test;
import 'features/chat/outbox/source_lost_prompt_test.dart'
    as outbox_source_lost_prompt_test;
import 'features/chat/packed_path_test.dart' as packed_path_test;
import 'features/chat/panel_playback_hold_test.dart'
    as panel_playback_hold_test;
import 'features/chat/panel_texture_warmer_test.dart'
    as panel_texture_warmer_test;
import 'features/chat/reference_media_sizes_test.dart'
    as reference_media_sizes_test;
import 'features/chat/save/chat_media_saves_test.dart'
    as save_chat_media_saves_test;
import 'features/chat/save/chat_save_entries_test.dart'
    as save_chat_save_entries_test;
import 'features/chat/save/chat_save_feedback_test.dart'
    as save_chat_save_feedback_test;
import 'features/chat/save/chat_save_menu_test.dart'
    as save_chat_save_menu_test;
import 'features/chat/save/chat_save_wiring_test.dart'
    as save_chat_save_wiring_test;
import 'features/chat/save/local_content_save_test.dart'
    as save_local_content_save_test;
import 'features/chat/save/own_item_save_test.dart' as save_own_item_save_test;
import 'features/chat/save/save_debug_actions_test.dart'
    as save_save_debug_actions_test;
import 'features/chat/save/save_debug_panel_test.dart'
    as save_save_debug_panel_test;
import 'features/chat/save/selection_save_test.dart'
    as save_selection_save_test;
import 'features/chat/save/viewer_save_test.dart' as save_viewer_save_test;
import 'features/chat/shipped_packs_seed_test.dart' as shipped_packs_seed_test;
import 'features/chat/spoiler_round_trip_test.dart' as spoiler_round_trip_test;
import 'features/chat/static_sticker_pack_test.dart'
    as static_sticker_pack_test;
import 'features/chat/static_sticker_pipeline_test.dart'
    as static_sticker_pipeline_test;
import 'features/chat/sticker_interaction_stub_test.dart'
    as sticker_interaction_stub_test;
import 'features/chat/sticker_message_body_test.dart'
    as sticker_message_body_test;
import 'features/chat/sync/backend_account_sync_test.dart'
    as sync_backend_account_sync_test;
import 'features/chat/sync/backend_sync_adapter_test.dart'
    as sync_backend_sync_adapter_test;
import 'features/chat/sync/backend_sync_source_test.dart'
    as sync_backend_sync_source_test;
import 'features/chat/sync/chat_filter_writer_test.dart'
    as sync_chat_filter_writer_test;
import 'features/chat/sync/chat_list_sync_test.dart'
    as sync_chat_list_sync_test;
import 'features/chat/sync/demo_outbox_sync_test.dart'
    as sync_demo_outbox_sync_test;
import 'features/chat/sync/demo_update_log_test.dart'
    as sync_demo_update_log_test;
import 'features/chat/sync/observed_backend_transport_test.dart'
    as sync_observed_backend_transport_test;
import 'features/chat/utils/message_menu_policy_test.dart'
    as utils_message_menu_policy_test;
import 'features/chat/video_sticker_pack_test.dart' as video_sticker_pack_test;
import 'features/chat/wallpaper/downloaded_pattern_test.dart'
    as downloaded_pattern_test;
import 'features/chat/widgets/link_url_dialog_test.dart'
    as widgets_link_url_dialog_test;
import 'features/chat_list/chat_list_archive_screen_test.dart'
    as chat_list_archive_screen_test;
import 'features/chat_list/chat_list_commands_screen_test.dart'
    as chat_list_commands_screen_test;
import 'features/chat_list/chat_list_drop_screen_test.dart'
    as chat_list_drop_screen_test;
import 'features/chat_list/chat_list_folders_screen_test.dart'
    as chat_list_folders_screen_test;
import 'features/chat_list/chat_list_header_screen_test.dart'
    as chat_list_header_screen_test;
import 'features/chat_list/chat_list_preview_screen_test.dart'
    as chat_list_preview_screen_test;
import 'features/chat_list/chat_list_swipe_screen_test.dart'
    as chat_list_swipe_screen_test;
import 'features/chat_list/chat_read_on_visible_test.dart'
    as chat_read_on_visible_test;
import 'features/logs/diagnostics_journal_test.dart'
    as diagnostics_journal_test;
import 'features/logs/journal_page_test.dart' as journal_page_test;
import 'features/notifications/account_notifications_test.dart'
    as notifications_account_notifications_test;
import 'features/notifications/app_notification_sink_test.dart'
    as notifications_app_notification_sink_test;
import 'features/notifications/local_notifications_test.dart'
    as notifications_local_notifications_test;
import 'features/notifications/notification_settings_section_test.dart'
    as notifications_notification_settings_section_test;
import 'features/notifications/notification_settings_store_test.dart'
    as notifications_notification_settings_store_test;
import 'features/notifications/notify_settings_codec_test.dart'
    as notifications_notify_settings_codec_test;
import 'features/notifications/push_notices_test.dart'
    as notifications_push_notices_test;
import 'features/presence/backend_presence_source_test.dart'
    as backend_presence_source_test;
import 'features/presence/demo_presence_test.dart' as demo_presence_test;
import 'features/streaming/streaming_screen_test.dart' as streaming_screen_test;
import 'flicker/gif_return_test.dart' as flicker_gif_return_test;
import 'flicker/hidden_panel_textures_test.dart'
    as flicker_hidden_panel_textures_test;
import 'flicker/pack_sheet_panel_flicker_test.dart'
    as flicker_pack_sheet_panel_flicker_test;
import 'flicker/pager_page_textures_test.dart'
    as flicker_pager_page_textures_test;
import 'flicker/panel_flash_test.dart' as flicker_panel_flash_test;
import 'flicker/panel_scroll_restart_test.dart'
    as flicker_panel_scroll_restart_test;
import 'flicker/panel_video_return_test.dart'
    as flicker_panel_video_return_test;
import 'flicker/playback_starvation_test.dart'
    as flicker_playback_starvation_test;
import 'flicker/shade_resume_test.dart' as flicker_shade_resume_test;
import 'flicker/strip_reopen_test.dart' as flicker_strip_reopen_test;
import 'flicker/thumbnail_fade_test.dart' as flicker_thumbnail_fade_test;
import 'frame_rate_boost_test.dart' as frame_rate_boost_test;
import 'glyph_probe_wiring_test.dart' as glyph_probe_wiring_test;
import 'golden/demo_emoji_message_golden_test.dart'
    as demo_emoji_message_golden_test;
import 'golden/demo_emoji_message_menu_golden_test.dart'
    as demo_emoji_message_menu_golden_test;
import 'golden/demo_widgets_golden_test.dart' as demo_widgets_golden_test;
import 'mapped_value_listenable_test.dart' as mapped_value_listenable_test;
import 'panel_perf/acceptance_runner_test.dart' as acceptance_runner_test;
import 'panel_perf/acceptance_test.dart' as acceptance_test;
import 'panel_perf/frame_metrics_test.dart' as frame_metrics_test;
import 'panel_perf/report_test.dart' as report_test;
import 'pre_ime_back_native_test.dart' as pre_ime_back_native_test;
import 'supabase_chat_data_source_test.dart' as supabase_chat_data_source_test;
import 'theme/demo_chat_theme_test.dart' as demo_chat_theme_test;
import 'theme/demo_markdown_theme_test.dart' as demo_markdown_theme_test;
import 'widgets/body_prefill_test.dart' as body_prefill_test;
import 'widgets/cached_label_test.dart' as cached_label_test;
import 'widgets/chat_composer_menu_test.dart' as chat_composer_menu_test;
import 'widgets/chat_composer_paste_toast_test.dart'
    as chat_composer_paste_toast_test;
import 'widgets/chat_composer_queries_test.dart' as chat_composer_queries_test;
import 'widgets/chat_composer_send_test.dart' as chat_composer_send_test;
import 'widgets/chat_composer_shortcuts_test.dart'
    as chat_composer_shortcuts_test;
import 'widgets/chat_draft_preview_bubble_test.dart'
    as chat_draft_preview_bubble_test;
import 'widgets/chat_drafts_test.dart' as chat_drafts_test;
import 'widgets/chat_edit_focus_screen_test.dart'
    as chat_edit_focus_screen_test;
import 'widgets/chat_edit_focus_test.dart' as chat_edit_focus_test;
import 'widgets/chat_header_test.dart' as chat_header_test;
import 'widgets/chat_input_set_test.dart' as chat_input_set_test;
import 'widgets/chat_input_wire_test.dart' as chat_input_wire_test;
import 'widgets/chat_link_preview_test.dart' as chat_link_preview_test;
import 'widgets/chat_list_held_open_test.dart' as chat_list_held_open_test;
import 'widgets/chat_media_viewer_test.dart' as chat_media_viewer_test;
import 'widgets/chat_open_at_last_read_test.dart'
    as chat_open_at_last_read_test;
import 'widgets/chat_preview_expand_test.dart' as chat_preview_expand_test;
import 'widgets/chat_preview_screen_test.dart' as chat_preview_screen_test;
import 'widgets/chat_scroll_to_bottom_button_test.dart'
    as chat_scroll_to_bottom_button_test;
import 'widgets/chat_selection_test.dart' as chat_selection_test;
import 'widgets/copy_feedback_test.dart' as copy_feedback_test;
import 'widgets/demo_emoji_message_menu_test.dart'
    as demo_emoji_message_menu_test;
import 'widgets/demo_emoji_message_test.dart' as demo_emoji_message_test;
import 'widgets/demo_media_bubble_test.dart' as demo_media_bubble_test;
import 'widgets/demo_message_bodies_test.dart' as demo_message_bodies_test;
import 'widgets/demo_message_edit_transition_test.dart'
    as demo_message_edit_transition_test;
import 'widgets/demo_message_markdown_registration_test.dart'
    as demo_message_markdown_registration_test;
import 'widgets/desktop_copy_shortcut_test.dart' as desktop_copy_shortcut_test;
import 'widgets/desktop_key_focus_test.dart' as desktop_key_focus_test;
import 'widgets/document_row_bubble_test.dart' as document_row_bubble_test;
import 'widgets/emoji_selection_clear_test.dart' as emoji_selection_clear_test;
import 'widgets/glyph_warmup_test.dart' as glyph_warmup_test;
import 'widgets/link_preview_card_containment_test.dart'
    as link_preview_card_containment_test;
import 'widgets/lottie_sticker_message_test.dart'
    as lottie_sticker_message_test;
import 'widgets/media_containment_test.dart' as media_containment_test;
import 'widgets/media_time_pill_test.dart' as media_time_pill_test;
import 'widgets/message_emoji_packs_test.dart' as message_emoji_packs_test;
import 'widgets/message_menu_album_item_test.dart'
    as message_menu_album_item_test;
import 'widgets/message_menu_media_test.dart' as message_menu_media_test;
import 'widgets/message_menu_test.dart' as message_menu_test;
import 'widgets/message_row_frame_test.dart' as message_row_frame_test;
import 'widgets/notes_dialog_test.dart' as notes_dialog_test;
import 'widgets/panel_keeps_composer_focus_test.dart'
    as panel_keeps_composer_focus_test;
import 'widgets/panel_menu_holds_popup_test.dart'
    as panel_menu_holds_popup_test;
import 'widgets/panel_scroll_keys_test.dart' as panel_scroll_keys_test;
import 'widgets/static_sticker_message_test.dart'
    as static_sticker_message_test;
import 'widgets/status_click_test.dart' as status_click_test;
import 'widgets/sticker_gif_pages_test.dart' as sticker_gif_pages_test;
import 'widgets/unread_boundary_background_test.dart'
    as unread_boundary_background_test;
import 'widgets/unread_separator_test.dart' as unread_separator_test;
import 'widgets/video_sticker_message_test.dart' as video_sticker_message_test;
import 'widgets/widget_chat_screen_bodies_test.dart'
    as widget_chat_screen_bodies_test;
import 'widgets/widget_chat_screen_media_test.dart'
    as widget_chat_screen_media_test;
import 'widgets/widget_chat_screen_source_test.dart'
    as widget_chat_screen_source_test;

void main() {
  group('widgets/chat_header_test.dart', chat_header_test.main);
  group('widgets/chat_list_held_open_test.dart', chat_list_held_open_test.main);
  group('widgets/chat_preview_expand_test.dart', chat_preview_expand_test.main);
  group('widgets/chat_preview_screen_test.dart', chat_preview_screen_test.main);
  group(
    'features/chat_list/chat_list_archive_screen_test.dart',
    chat_list_archive_screen_test.main,
  );
  group(
    'features/chat_list/chat_list_commands_screen_test.dart',
    chat_list_commands_screen_test.main,
  );
  group(
    'features/chat_list/chat_list_drop_screen_test.dart',
    chat_list_drop_screen_test.main,
  );
  group(
    'features/chat_list/chat_list_folders_screen_test.dart',
    chat_list_folders_screen_test.main,
  );
  group(
    'features/chat_list/chat_list_header_screen_test.dart',
    chat_list_header_screen_test.main,
  );
  group(
    'features/chat_list/chat_list_preview_screen_test.dart',
    chat_list_preview_screen_test.main,
  );
  group(
    'features/chat_list/chat_list_swipe_screen_test.dart',
    chat_list_swipe_screen_test.main,
  );
  group(
    'features/chat_list/chat_read_on_visible_test.dart',
    chat_read_on_visible_test.main,
  );
  group('widgets/document_row_bubble_test.dart', document_row_bubble_test.main);
  group(
    'features/chat/reference_media_sizes_test.dart',
    reference_media_sizes_test.main,
  );
  group(
    'features/streaming/streaming_screen_test.dart',
    streaming_screen_test.main,
  );
  group(
    'features/logs/diagnostics_journal_test.dart',
    diagnostics_journal_test.main,
  );
  group('features/logs/journal_page_test.dart', journal_page_test.main);
  group(
    'features/notifications/account_notifications_test.dart',
    notifications_account_notifications_test.main,
  );
  group(
    'features/notifications/app_notification_sink_test.dart',
    notifications_app_notification_sink_test.main,
  );
  group(
    'features/notifications/local_notifications_test.dart',
    notifications_local_notifications_test.main,
  );
  group(
    'features/notifications/notification_settings_section_test.dart',
    notifications_notification_settings_section_test.main,
  );
  group(
    'features/notifications/notification_settings_store_test.dart',
    notifications_notification_settings_store_test.main,
  );
  group(
    'features/notifications/notify_settings_codec_test.dart',
    notifications_notify_settings_codec_test.main,
  );
  group(
    'features/notifications/push_notices_test.dart',
    notifications_push_notices_test.main,
  );
  group(
    'features/presence/backend_presence_source_test.dart',
    backend_presence_source_test.main,
  );
  group('features/presence/demo_presence_test.dart', demo_presence_test.main);
  group('flicker/gif_return_test.dart', flicker_gif_return_test.main);
  group(
    'flicker/hidden_panel_textures_test.dart',
    flicker_hidden_panel_textures_test.main,
  );
  group(
    'flicker/pack_sheet_panel_flicker_test.dart',
    flicker_pack_sheet_panel_flicker_test.main,
  );
  group(
    'flicker/pager_page_textures_test.dart',
    flicker_pager_page_textures_test.main,
  );
  group('flicker/panel_flash_test.dart', flicker_panel_flash_test.main);
  group(
    'flicker/panel_scroll_restart_test.dart',
    flicker_panel_scroll_restart_test.main,
  );
  group(
    'flicker/panel_video_return_test.dart',
    flicker_panel_video_return_test.main,
  );
  group(
    'flicker/playback_starvation_test.dart',
    flicker_playback_starvation_test.main,
  );
  group('flicker/shade_resume_test.dart', flicker_shade_resume_test.main);
  group('flicker/strip_reopen_test.dart', flicker_strip_reopen_test.main);
  group('flicker/thumbnail_fade_test.dart', flicker_thumbnail_fade_test.main);
  group('app/app_binding_test.dart', app_binding_test.main);
  group('app/app_chrome_text_test.dart', app_chrome_text_test.main);
  group('app/app_platform_policy_test.dart', app_platform_policy_test.main);
  group(
    'feature/initialization/initialize_dependencies_test.dart',
    initialize_dependencies_test.main,
  );
  group('app/app_surface_keyboard_test.dart', app_surface_keyboard_test.main);
  group('feature/initialization/initialization_test.dart', boot_test.main);
  group(
    'app/demo_media_loading_style_test.dart',
    demo_media_loading_style_test.main,
  );
  group('app/cache_directory_test.dart', cache_directory_test.main);
  group('app/drift_web_assets_test.dart', drift_web_assets_test.main);
  group('feature/initialization/error_log_test.dart', error_log_test.main);
  group('common/database/database_test.dart', app_database_test.main);
  group('common/widgets/example_sheet_test.dart', example_sheet_test.main);
  group(
    'features/chat/debug/chat_debug_sheet_test.dart',
    chat_debug_sheet_test.main,
  );
  group('drift/app/migration_test.dart', app_database_migration_test.main);
  group(
    'feature/initialization/app_migrator_test.dart',
    app_migrator_test.main,
  );
  group(
    'feature/initialization/listener_errors_test.dart',
    listener_errors_test.main,
  );
  group('app/lottie_playback_cache_test.dart', lottie_playback_cache_test.main);
  group('app/lottie_playback_pixel_test.dart', lottie_playback_pixel_test.main);
  group('app/lottie_playback_test.dart', lottie_playback_test.main);
  group(
    'app/notification_prompt_gate_test.dart',
    notification_prompt_gate_test.main,
  );
  group('app/notification_prompt_test.dart', notification_prompt_test.main);
  group(
    'app/overlay_pause_observer_test.dart',
    overlay_pause_observer_test.main,
  );
  group('app/scrolling_surfaces_test.dart', scrolling_surfaces_test.main);
  group('app/system_reduced_motion_test.dart', system_reduced_motion_test.main);
  group('app/video_playback_pixel_test.dart', video_playback_pixel_test.main);
  group('app/video_playback_test.dart', video_playback_test.main);
  group(
    'backend_chat_data_source_test.dart',
    backend_chat_data_source_test.main,
  );
  group('chat_center_band_store_test.dart', chat_center_band_store_test.main);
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
  group('chat_viewport_insets_test.dart', chat_viewport_insets_test.main);
  group(
    'features/chat/menu_padding_sites_test.dart',
    menu_padding_sites_test.main,
  );
  group(
    'features/chat/message_editability_test.dart',
    message_editability_test.main,
  );
  group(
    'features/chat/outbox/demo_delivery_test.dart',
    outbox_demo_delivery_test.main,
  );
  group(
    'features/chat/outbox/demo_local_id_store_test.dart',
    outbox_demo_local_id_store_test.main,
  );
  group(
    'features/chat/outbox/demo_outbox_test.dart',
    outbox_demo_outbox_test.main,
  );
  group(
    'features/chat/outbox/demo_action_log_test.dart',
    outbox_demo_action_log_test.main,
  );
  group(
    'features/chat/outbox/demo_media_edits_test.dart',
    outbox_demo_media_edits_test.main,
  );
  group(
    'features/chat/outbox/demo_send_progress_test.dart',
    outbox_demo_send_progress_test.main,
  );
  group(
    'features/chat/outbox/demo_sent_files_test.dart',
    outbox_demo_sent_files_test.main,
  );
  group(
    'features/chat/outbox/demo_pending_edits_test.dart',
    outbox_demo_pending_edits_test.main,
  );
  group(
    'features/chat/outbox/demo_outbox_eviction_test.dart',
    outbox_demo_outbox_eviction_test.main,
  );
  group(
    'features/chat/outbox/outbox_restart_test.dart',
    outbox_outbox_restart_test.main,
  );
  group(
    'features/chat/outbox/demo_outgoing_payload_test.dart',
    outbox_demo_outgoing_payload_test.main,
  );
  group(
    'features/chat/outbox/demo_outgoing_time_test.dart',
    outbox_demo_outgoing_time_test.main,
  );
  group(
    'features/chat/outbox/demo_held_answer_test.dart',
    outbox_demo_held_answer_test.main,
  );
  group(
    'features/chat/outbox/demo_transfers_test.dart',
    outbox_demo_transfers_test.main,
  );
  group(
    'features/chat/outbox/failed_badge_style_test.dart',
    outbox_failed_badge_style_test.main,
  );
  group(
    'features/chat/outbox/failed_meta_row_test.dart',
    outbox_failed_meta_row_test.main,
  );
  group(
    'features/chat/outbox/lost_photo_edit_test.dart',
    outbox_lost_photo_edit_test.main,
  );
  group(
    'features/chat/outbox/lost_video_edit_test.dart',
    outbox_lost_video_edit_test.main,
  );
  group(
    'features/chat/outbox/library_upload_reuse_test.dart',
    outbox_library_upload_reuse_test.main,
  );
  group(
    'features/chat/outbox/backend_outbox_test.dart',
    outbox_backend_outbox_test.main,
  );
  group(
    'features/chat/outbox/send_order_test.dart',
    outbox_send_order_test.main,
  );
  group(
    'features/chat/outbox/media_send_test.dart',
    outbox_media_send_test.main,
  );
  group(
    'features/chat/outbox/outgoing_badge_rtl_test.dart',
    outbox_outgoing_badge_rtl_test.main,
  );
  group(
    'features/chat/outbox/outgoing_status_screen_test.dart',
    outbox_outgoing_status_screen_test.main,
  );
  group(
    'features/chat/outbox/demo_outgoing_media_test.dart',
    outbox_demo_outgoing_media_test.main,
  );
  group(
    'features/chat/outbox/demo_status_motion_test.dart',
    outbox_demo_status_motion_test.main,
  );
  group(
    'features/chat/outbox/outgoing_album_fill_test.dart',
    outbox_outgoing_album_fill_test.main,
  );
  group(
    'features/chat/outbox/outgoing_media_bubble_test.dart',
    outbox_outgoing_media_bubble_test.main,
  );
  group(
    'features/chat/outbox/outgoing_picture_test.dart',
    outbox_outgoing_picture_test.main,
  );
  group(
    'features/chat/outbox/outgoing_row_appearance_test.dart',
    outbox_outgoing_row_appearance_test.main,
  );
  group(
    'features/chat/outbox/demo_upload_transport_test.dart',
    outbox_demo_upload_transport_test.main,
  );
  group(
    'features/chat/outbox/demo_chat_server_test.dart',
    outbox_demo_chat_server_test.main,
  );
  group(
    'features/chat/outbox/demo_connection_test.dart',
    outbox_demo_connection_test.main,
  );
  group(
    'features/chat/outbox/demo_server_script_sheet_test.dart',
    outbox_demo_server_script_sheet_test.main,
  );
  group(
    'features/chat/save/chat_save_entries_test.dart',
    save_chat_save_entries_test.main,
  );
  group(
    'features/chat/save/chat_media_saves_test.dart',
    save_chat_media_saves_test.main,
  );
  group(
    'features/chat/save/chat_save_feedback_test.dart',
    save_chat_save_feedback_test.main,
  );
  group(
    'features/chat/save/chat_save_menu_test.dart',
    save_chat_save_menu_test.main,
  );
  group(
    'features/chat/save/selection_save_test.dart',
    save_selection_save_test.main,
  );
  group(
    'features/chat/save/chat_save_wiring_test.dart',
    save_chat_save_wiring_test.main,
  );
  group(
    'features/chat/sync/backend_account_sync_test.dart',
    sync_backend_account_sync_test.main,
  );
  group(
    'features/chat/sync/backend_sync_adapter_test.dart',
    sync_backend_sync_adapter_test.main,
  );
  group(
    'features/chat/sync/backend_sync_source_test.dart',
    sync_backend_sync_source_test.main,
  );
  group(
    'features/chat/sync/chat_list_sync_test.dart',
    sync_chat_list_sync_test.main,
  );
  group(
    'features/chat/sync/demo_update_log_test.dart',
    sync_demo_update_log_test.main,
  );
  group(
    'features/chat/sync/chat_filter_writer_test.dart',
    sync_chat_filter_writer_test.main,
  );
  group(
    'features/chat/sync/demo_outbox_sync_test.dart',
    sync_demo_outbox_sync_test.main,
  );
  group(
    'features/chat/sync/observed_backend_transport_test.dart',
    sync_observed_backend_transport_test.main,
  );
  group(
    'features/chat/files/chat_file_actions_test.dart',
    files_chat_file_actions_test.main,
  );
  group(
    'features/chat/save/local_content_save_test.dart',
    save_local_content_save_test.main,
  );
  group(
    'features/chat/save/own_item_save_test.dart',
    save_own_item_save_test.main,
  );
  group(
    'features/chat/save/save_debug_actions_test.dart',
    save_save_debug_actions_test.main,
  );
  group(
    'features/chat/save/save_debug_panel_test.dart',
    save_save_debug_panel_test.main,
  );
  group('features/chat/save/viewer_save_test.dart', save_viewer_save_test.main);
  group(
    'features/chat/utils/message_menu_policy_test.dart',
    utils_message_menu_policy_test.main,
  );
  group(
    'features/chat/outbox/outbox_debug_actions_test.dart',
    outbox_outbox_debug_actions_test.main,
  );
  group(
    'features/chat/outbox/outbox_debug_panel_test.dart',
    outbox_outbox_debug_panel_test.main,
  );
  group(
    'features/chat/outbox/sending_item_menu_test.dart',
    outbox_sending_item_menu_test.main,
  );
  group(
    'features/chat/outbox/source_lost_prompt_test.dart',
    outbox_source_lost_prompt_test.main,
  );
  group(
    'features/chat/outbox/bulk_media_send_test.dart',
    outbox_bulk_media_send_test.main,
  );
  group(
    'features/chat/outbox/chat_outbox_screen_test.dart',
    outbox_chat_outbox_screen_test.main,
  );
  group(
    'features/chat/chat_message_preview_test.dart',
    chat_message_preview_test.main,
  );
  group(
    'features/chat/sticker_message_body_test.dart',
    sticker_message_body_test.main,
  );
  group('frame_rate_boost_test.dart', frame_rate_boost_test.main);
  group('common/capture_media_test.dart', capture_media_test.main);
  group('common/chat_kind_test.dart', chat_kind_test.main);
  group(
    'common/chat_message_markdown_test.dart',
    chat_message_markdown_test.main,
  );
  group('common/lab_net_test.dart', lab_net_test.main);
  group('common/lab_texture_host_test.dart', lab_texture_host_test.main);
  group('common/pointer_tape_test.dart', pointer_tape_test.main);
  group('common/russian_plural_test.dart', russian_plural_test.main);
  group('common/scroll_lab_glass_test.dart', scroll_lab_glass_test.main);
  group('common/mouse_back_button_test.dart', mouse_back_button_test.main);
  group(
    'features/chat/animated_emoji_pack_test.dart',
    animated_emoji_pack_test.main,
  );
  group('features/chat/chat_body_host_test.dart', chat_body_host_test.main);
  group('features/chat/chat_open_window_test.dart', chat_open_window_test.main);
  group(
    'features/chat/chat_reading_position_test.dart',
    chat_reading_position_test.main,
  );
  group(
    'features/chat/chat_body_markdown_test.dart',
    chat_body_markdown_test.main,
  );
  group(
    'features/chat/chat_composer_spec_test.dart',
    chat_composer_spec_test.main,
  );
  group('features/chat/chat_copy_test.dart', chat_copy_test.main);
  group(
    'features/chat/chat_texture_warmer_test.dart',
    chat_texture_warmer_test.main,
  );
  group('features/chat/packed_path_test.dart', packed_path_test.main);
  group(
    'features/chat/wallpaper/downloaded_pattern_test.dart',
    downloaded_pattern_test.main,
  );
  group(
    'features/chat/panel_playback_hold_test.dart',
    panel_playback_hold_test.main,
  );
  group(
    'features/chat/panel_texture_warmer_test.dart',
    panel_texture_warmer_test.main,
  );
  group(
    'features/chat/chat_data_source_bodies_test.dart',
    chat_data_source_bodies_test.main,
  );
  group(
    'features/chat/media_viewer/chat_media_history_test.dart',
    media_viewer_chat_media_history_test.main,
  );
  group(
    'features/chat/media_viewer/chat_wide_viewer_test.dart',
    media_viewer_chat_wide_viewer_test.main,
  );
  group(
    'features/chat/media_viewer/viewer_open_time_test.dart',
    media_viewer_viewer_open_time_test.main,
  );
  group(
    'features/chat/chat_draft_options_test.dart',
    chat_draft_options_test.main,
  );
  group('features/chat/chat_draft_store_test.dart', chat_draft_store_test.main);
  group('features/chat/feedback_surface_test.dart', feedback_surface_test.main);
  group(
    'features/chat/chat_received_link_preview_test.dart',
    chat_received_link_preview_test.main,
  );
  group(
    'features/chat/joined_collection_source_test.dart',
    joined_collection_source_test.main,
  );
  group(
    'features/chat/backend_message_cache_test.dart',
    backend_message_cache_test.main,
  );
  group('features/chat/bundled_packs_test.dart', bundled_packs_test.main);
  group(
    'features/chat/lottie_sticker_pipeline_test.dart',
    lottie_sticker_pipeline_test.main,
  );
  group(
    'widgets/lottie_sticker_message_test.dart',
    lottie_sticker_message_test.main,
  );
  group(
    'features/chat/lottie_sticker_pack_test.dart',
    lottie_sticker_pack_test.main,
  );
  group(
    'features/chat/static_sticker_pack_test.dart',
    static_sticker_pack_test.main,
  );
  group(
    'features/chat/video_sticker_pack_test.dart',
    video_sticker_pack_test.main,
  );
  group(
    'features/chat/static_sticker_pipeline_test.dart',
    static_sticker_pipeline_test.main,
  );
  group(
    'widgets/static_sticker_message_test.dart',
    static_sticker_message_test.main,
  );
  group('widgets/sticker_gif_pages_test.dart', sticker_gif_pages_test.main);
  group(
    'widgets/video_sticker_message_test.dart',
    video_sticker_message_test.main,
  );
  group(
    'features/chat/chat_messages_copy_format_test.dart',
    chat_messages_copy_format_test.main,
  );
  group(
    'features/chat/composer_keyboard_intent_host_test.dart',
    composer_keyboard_intent_host_test.main,
  );
  group(
    'features/chat/corpus_sticker_pack_test.dart',
    corpus_sticker_pack_test.main,
  );
  group('features/chat/giphy_client_test.dart', giphy_client_test.main);
  group('features/chat/giphy_content_test.dart', giphy_content_test.main);
  group('features/chat/giphy_gif_source_test.dart', giphy_gif_source_test.main);
  group('features/chat/history_changes_test.dart', history_changes_test.main);
  group(
    'features/chat/http_open_graph_resolver_test.dart',
    http_open_graph_resolver_test.main,
  );
  group('features/chat/document_embed_test.dart', document_embed_test.main);
  group('features/chat/emoji_chrome_test.dart', emoji_chrome_test.main);
  group(
    'features/chat/emoji_service_colors_test.dart',
    emoji_service_colors_test.main,
  );
  group(
    'features/chat/capabilities/capabilities_switcher_test.dart',
    capabilities_switcher_test.main,
  );
  group(
    'features/chat/capabilities/chat_capabilities_host_test.dart',
    chat_capabilities_host_test.main,
  );
  group(
    'features/chat/capabilities/chat_panel_availability_test.dart',
    chat_panel_availability_test.main,
  );
  group(
    'features/chat/capabilities/chat_protection_host_test.dart',
    chat_protection_host_test.main,
  );
  group('features/chat/chat_back_policy_test.dart', chat_back_policy_test.main);
  group('features/chat/chat_drop_zones_test.dart', chat_drop_zones_test.main);
  group(
    'features/chat/chat_header_screen_test.dart',
    chat_header_screen_test.main,
  );
  group('features/chat/large_emoji_test.dart', large_emoji_test.main);
  group(
    'features/chat/message_corner_setting_test.dart',
    message_corner_setting_test.main,
  );
  group(
    'features/chat/deferred_library_view_test.dart',
    deferred_library_view_test.main,
  );
  group(
    'features/chat/demo_video_sources_test.dart',
    demo_video_sources_test.main,
  );
  group(
    'features/chat/library_content_source_test.dart',
    library_content_source_test.main,
  );
  group('features/chat/chat_bulletins_test.dart', chat_bulletins_test.main);
  group('features/chat/chat_pack_sheets_test.dart', chat_pack_sheets_test.main);
  group(
    'features/chat/chat_pack_targets_test.dart',
    chat_pack_targets_test.main,
  );
  group(
    'features/chat/installed_packs_source_test.dart',
    installed_packs_source_test.main,
  );
  group(
    'features/chat/shipped_packs_seed_test.dart',
    shipped_packs_seed_test.main,
  );
  group('features/chat/link_activation_test.dart', link_activation_test.main);
  group(
    'features/chat/spoiler_round_trip_test.dart',
    spoiler_round_trip_test.main,
  );
  group(
    'features/chat/sticker_interaction_stub_test.dart',
    sticker_interaction_stub_test.main,
  );
  group('glyph_probe_wiring_test.dart', glyph_probe_wiring_test.main);
  group(
    'golden/demo_emoji_message_golden_test.dart',
    demo_emoji_message_golden_test.main,
  );
  group(
    'golden/demo_emoji_message_menu_golden_test.dart',
    demo_emoji_message_menu_golden_test.main,
  );
  group('golden/demo_widgets_golden_test.dart', demo_widgets_golden_test.main);
  group('mapped_value_listenable_test.dart', mapped_value_listenable_test.main);
  group('panel_perf/acceptance_runner_test.dart', acceptance_runner_test.main);
  group('panel_perf/acceptance_test.dart', acceptance_test.main);
  group('panel_perf/frame_metrics_test.dart', frame_metrics_test.main);
  group('panel_perf/report_test.dart', report_test.main);
  group('pre_ime_back_native_test.dart', pre_ime_back_native_test.main);
  group(
    'supabase_chat_data_source_test.dart',
    supabase_chat_data_source_test.main,
  );
  group('theme/demo_chat_theme_test.dart', demo_chat_theme_test.main);
  group('theme/demo_markdown_theme_test.dart', demo_markdown_theme_test.main);
  group('widgets/body_prefill_test.dart', body_prefill_test.main);
  group('widgets/cached_label_test.dart', cached_label_test.main);
  group('widgets/chat_composer_menu_test.dart', chat_composer_menu_test.main);
  group(
    'widgets/chat_composer_paste_toast_test.dart',
    chat_composer_paste_toast_test.main,
  );
  group(
    'widgets/chat_composer_queries_test.dart',
    chat_composer_queries_test.main,
  );
  group('widgets/chat_composer_send_test.dart', chat_composer_send_test.main);
  group(
    'widgets/chat_composer_shortcuts_test.dart',
    chat_composer_shortcuts_test.main,
  );
  group('widgets/chat_drafts_test.dart', chat_drafts_test.main);
  group(
    'widgets/chat_edit_focus_screen_test.dart',
    chat_edit_focus_screen_test.main,
  );
  group('widgets/chat_edit_focus_test.dart', chat_edit_focus_test.main);
  group('widgets/chat_input_set_test.dart', chat_input_set_test.main);
  group('widgets/chat_input_wire_test.dart', chat_input_wire_test.main);
  group(
    'widgets/chat_draft_preview_bubble_test.dart',
    chat_draft_preview_bubble_test.main,
  );
  group('widgets/chat_link_preview_test.dart', chat_link_preview_test.main);
  group(
    'widgets/chat_open_at_last_read_test.dart',
    chat_open_at_last_read_test.main,
  );
  group(
    'widgets/chat_scroll_to_bottom_button_test.dart',
    chat_scroll_to_bottom_button_test.main,
  );
  group('widgets/chat_selection_test.dart', chat_selection_test.main);
  group(
    'widgets/demo_emoji_message_menu_test.dart',
    demo_emoji_message_menu_test.main,
  );
  group('widgets/copy_feedback_test.dart', copy_feedback_test.main);
  group('widgets/demo_emoji_message_test.dart', demo_emoji_message_test.main);
  group('widgets/chat_media_viewer_test.dart', chat_media_viewer_test.main);
  group('widgets/demo_media_bubble_test.dart', demo_media_bubble_test.main);
  group(
    'widgets/link_preview_card_containment_test.dart',
    link_preview_card_containment_test.main,
  );
  group('widgets/media_containment_test.dart', media_containment_test.main);
  group('widgets/media_time_pill_test.dart', media_time_pill_test.main);
  group('widgets/demo_message_bodies_test.dart', demo_message_bodies_test.main);
  group(
    'widgets/demo_message_edit_transition_test.dart',
    demo_message_edit_transition_test.main,
  );
  group(
    'widgets/demo_message_markdown_registration_test.dart',
    demo_message_markdown_registration_test.main,
  );
  group(
    'widgets/desktop_copy_shortcut_test.dart',
    desktop_copy_shortcut_test.main,
  );
  group('widgets/desktop_key_focus_test.dart', desktop_key_focus_test.main);
  group(
    'widgets/emoji_selection_clear_test.dart',
    emoji_selection_clear_test.main,
  );
  group('widgets/glyph_warmup_test.dart', glyph_warmup_test.main);
  group('widgets/message_emoji_packs_test.dart', message_emoji_packs_test.main);
  group(
    'widgets/message_menu_album_item_test.dart',
    message_menu_album_item_test.main,
  );
  group('widgets/message_menu_media_test.dart', message_menu_media_test.main);
  group('widgets/message_menu_test.dart', message_menu_test.main);
  group('widgets/message_row_frame_test.dart', message_row_frame_test.main);
  group(
    'features/chat/widgets/link_url_dialog_test.dart',
    widgets_link_url_dialog_test.main,
  );
  group('widgets/notes_dialog_test.dart', notes_dialog_test.main);
  group(
    'widgets/panel_keeps_composer_focus_test.dart',
    panel_keeps_composer_focus_test.main,
  );
  group('widgets/panel_scroll_keys_test.dart', panel_scroll_keys_test.main);
  group(
    'widgets/panel_menu_holds_popup_test.dart',
    panel_menu_holds_popup_test.main,
  );
  group('widgets/status_click_test.dart', status_click_test.main);
  group(
    'widgets/unread_boundary_background_test.dart',
    unread_boundary_background_test.main,
  );
  group('widgets/unread_separator_test.dart', unread_separator_test.main);
  group(
    'widgets/widget_chat_screen_bodies_test.dart',
    widget_chat_screen_bodies_test.main,
  );
  group(
    'widgets/widget_chat_screen_media_test.dart',
    widget_chat_screen_media_test.main,
  );
  group(
    'widgets/widget_chat_screen_source_test.dart',
    widget_chat_screen_source_test.main,
  );
  group(
    'features/chat/chat_caption_dock_test.dart',
    chat_caption_dock_test.main,
  );
  group('app/demo_editor_skin_test.dart', app_demo_editor_skin_test.main);
  group(
    'features/chat/edit/attach_edits_test.dart',
    edit_attach_edits_test.main,
  );
  group(
    'features/chat/edit/chat_attach_edit_test.dart',
    edit_chat_attach_edit_test.main,
  );
  group(
    'features/chat/edit/chat_media_edit_screen_test.dart',
    edit_chat_media_edit_screen_test.main,
  );
  group(
    'features/chat/edit/chat_media_edit_test.dart',
    edit_chat_media_edit_test.main,
  );
  group(
    'features/chat/edit/demo_pictures_test.dart',
    edit_demo_pictures_test.main,
  );
  group('features/chat/edit/kept_edits_test.dart', edit_kept_edits_test.main);
  group(
    'features/chat/edit/editor_content_test.dart',
    edit_editor_content_test.main,
  );
  group(
    'features/chat/edit/editor_emoji_panel_test.dart',
    edit_editor_emoji_panel_test.main,
  );
  group(
    'features/chat/edit/moving_content_test.dart',
    edit_moving_content_test.main,
  );
  group(
    'features/chat/outbox/demo_work_files_test.dart',
    outbox_demo_work_files_test.main,
  );
  group(
    'features/chat/outbox/edited_photo_send_test.dart',
    outbox_edited_photo_send_test.main,
  );
  group(
    'features/chat/outbox/edited_video_send_test.dart',
    outbox_edited_video_send_test.main,
  );
  group('features/chat/chat_attach_back_test.dart', chat_attach_back_test.main);
  group('features/chat/chat_attach_spam_test.dart', chat_attach_spam_test.main);
  group('features/chat/chat_box_album_test.dart', chat_box_album_test.main);
  group(
    'features/chat/chat_attach_messages_test.dart',
    chat_attach_messages_test.main,
  );
  group(
    'features/chat/chat_attach_ownership_test.dart',
    chat_attach_ownership_test.main,
  );
}
