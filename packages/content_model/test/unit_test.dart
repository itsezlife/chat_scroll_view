/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:test/test.dart';

import 'collection/collection_id_test.dart' as collection_id_test;
import 'collection/collection_test.dart' as collection_test;
import 'connection/connection_grace_test.dart' as connection_grace_test;
import 'connection/connection_monitor_test.dart' as connection_monitor_test;
import 'connection/transport_link_test.dart' as transport_link_test;
import 'data/message_catch_up_test.dart' as message_catch_up_test;
import 'data/seams_test.dart' as seams_test;
import 'diagnostics/chat_diagnostics_test.dart' as chat_diagnostics_test;
import 'emoji/emoji_entry_test.dart' as emoji_entry_test;
import 'emoji/emoji_only_text_test.dart' as emoji_only_text_test;
import 'identity/content_descriptor_test.dart' as content_descriptor_test;
import 'identity/content_key_test.dart' as content_key_test;
import 'identity/inline_content_ref_test.dart' as inline_content_ref_test;
import 'link_preview/link_preview_resolver_test.dart'
    as link_preview_resolver_test;
import 'link_preview/link_preview_test.dart' as link_preview_test;
import 'link_preview/link_preview_wire_test.dart' as link_preview_wire_test;
import 'markdown/markdown_blocks_test.dart' as markdown_blocks_test;
import 'markdown/markdown_codec_test.dart' as markdown_codec_test;
import 'markdown/markdown_decode_test.dart' as markdown_decode_test;
import 'markdown/markdown_encode_test.dart' as markdown_encode_test;
import 'markdown/markdown_list_test.dart' as markdown_list_test;
import 'markdown/markdown_round_trip_test.dart' as markdown_round_trip_test;
import 'markdown/markdown_username_hashtag_test.dart'
    as markdown_username_hashtag_test;
import 'media/media_countdown_test.dart' as media_countdown_test;
import 'media/media_item_codec_test.dart' as media_item_codec_test;
import 'media/media_item_test.dart' as media_item_test;
import 'media/music_policy_test.dart' as music_policy_test;
import 'media/waveform_test.dart' as waveform_test;
import 'notifications/message_notifications_test.dart'
    as message_notifications_test;
import 'notifications/notice_alert_rules_test.dart' as notice_alert_rules_test;
import 'notifications/notice_alert_test.dart' as notice_alert_test;
import 'notifications/notice_board_test.dart' as notice_board_test;
import 'notifications/notice_payload_codec_test.dart'
    as notice_payload_codec_test;
import 'notifications/notice_sound_test.dart' as notice_sound_test;
import 'notifications/notice_sounds_codec_test.dart'
    as notice_sounds_codec_test;
import 'notifications/notice_text_test.dart' as notice_text_test;
import 'notifications/notification_policy_test.dart'
    as notification_policy_test;
import 'notifications/playable_notice_sound_test.dart'
    as playable_notice_sound_test;
import 'notifications/tone_rules_test.dart' as tone_rules_test;
import 'pack/pack_test.dart' as pack_test;
import 'presence/presence_test.dart' as presence_test;
import 'reactions/effective_reactions_test.dart' as effective_reactions_test;
import 'reactions/reaction_chip_order_test.dart' as reaction_chip_order_test;
import 'reactions/reaction_picker_sources_test.dart'
    as reaction_picker_sources_test;
import 'reactions/reaction_seams_test.dart' as reaction_seams_test;
import 'reactions/reaction_set_codec_test.dart' as reaction_set_codec_test;
import 'reactions/reaction_strip_order_test.dart' as reaction_strip_order_test;
import 'reactions/reaction_tap_test.dart' as reaction_tap_test;
import 'reactions/reaction_test.dart' as reaction_test;
import 'rich_text/code_block_test.dart' as code_block_test;
import 'rich_text/entity_detection_test.dart' as entity_detection_test;
import 'rich_text/list_test.dart' as list_test;
import 'rich_text/rich_text_edit_test.dart' as rich_text_edit_test;
import 'rich_text/rich_text_json_test.dart' as rich_text_json_test;
import 'rich_text/rich_text_test.dart' as rich_text_test;
import 'rich_text/typed_markdown_test.dart' as typed_markdown_test;
import 'rich_text/username_hashtag_test.dart' as username_hashtag_test;
import 'store/caching_pack_source_test.dart' as caching_pack_source_test;
import 'store/deferred_recents_store_test.dart' as deferred_recents_store_test;
import 'store/key_value_library_storage_test.dart'
    as key_value_library_storage_test;
import 'store/key_value_preference_store_test.dart'
    as key_value_preference_store_test;
import 'store/key_value_recents_store_test.dart'
    as key_value_recents_store_test;
import 'store/latest_map_test.dart' as latest_map_test;
import 'store/loaded_stores_only_test.dart' as loaded_stores_only_test;
import 'store/stored_content_library_test.dart' as stored_content_library_test;
import 'store/write_behind_record_test.dart' as write_behind_record_test;
import 'sync/chat_filter_test.dart' as chat_filter_test;
import 'sync/chat_list_patch_test.dart' as chat_list_patch_test;
import 'sync/chat_list_test.dart' as chat_list_test;
import 'sync/chat_summary_test.dart' as chat_summary_test;
import 'sync/content_opened_test.dart' as content_opened_test;
import 'sync/message_preview_policy_test.dart' as message_preview_policy_test;
import 'sync/message_preview_test.dart' as message_preview_test;
import 'sync/sync_application_test.dart' as sync_application_test;
import 'sync/sync_engine_test.dart' as sync_engine_test;
import 'sync/update_batch_test.dart' as update_batch_test;
import 'testing/fake_collection_source_test.dart'
    as fake_collection_source_test;
import 'testing/fake_content_library_test.dart' as fake_content_library_test;
import 'testing/fake_content_opened_report_test.dart'
    as fake_content_opened_report_test;
import 'testing/fake_content_resolver_test.dart' as fake_content_resolver_test;
import 'testing/fake_glyph_support_test.dart' as fake_glyph_support_test;
import 'testing/fake_key_value_store_test.dart' as fake_key_value_store_test;
import 'testing/fake_keyword_source_test.dart' as fake_keyword_source_test;
import 'testing/fake_library_storage_test.dart' as fake_library_storage_test;
import 'testing/fake_link_preview_resolver_test.dart'
    as fake_link_preview_resolver_test;
import 'testing/fake_message_cache_test.dart' as fake_message_cache_test;
import 'testing/fake_notification_sink_test.dart'
    as fake_notification_sink_test;
import 'testing/fake_pack_source_test.dart' as fake_pack_source_test;
import 'testing/fake_preference_store_test.dart' as fake_preference_store_test;
import 'testing/fake_quiet_modes_test.dart' as fake_quiet_modes_test;
import 'testing/fake_recents_store_test.dart' as fake_recents_store_test;
import 'testing/fake_rich_clipboard_test.dart' as fake_rich_clipboard_test;
import 'testing/fake_search_source_test.dart' as fake_search_source_test;
import 'testing/fake_sync_source_test.dart' as fake_sync_source_test;
import 'testing/fake_sync_store_test.dart' as fake_sync_store_test;
import 'testing/fake_tone_catalog_test.dart' as fake_tone_catalog_test;
import 'testing/fake_transcription_test.dart' as fake_transcription_test;
import 'testing/recording_diagnostics_test.dart' as recording_diagnostics_test;
import 'transcription/transcribed_word_test.dart' as transcribed_word_test;
import 'transcription/transcription_board_test.dart'
    as transcription_board_test;
import 'transcription/transcription_policy_test.dart'
    as transcription_policy_test;

void main() {
  group('collection/collection_id_test.dart', collection_id_test.main);
  group('collection/collection_test.dart', collection_test.main);
  group('connection/connection_grace_test.dart', connection_grace_test.main);
  group(
    'connection/connection_monitor_test.dart',
    connection_monitor_test.main,
  );
  group('connection/transport_link_test.dart', transport_link_test.main);
  group('data/message_catch_up_test.dart', message_catch_up_test.main);
  group('data/seams_test.dart', seams_test.main);
  group('diagnostics/chat_diagnostics_test.dart', chat_diagnostics_test.main);
  group('emoji/emoji_entry_test.dart', emoji_entry_test.main);
  group('emoji/emoji_only_text_test.dart', emoji_only_text_test.main);
  group('identity/content_descriptor_test.dart', content_descriptor_test.main);
  group('identity/content_key_test.dart', content_key_test.main);
  group('identity/inline_content_ref_test.dart', inline_content_ref_test.main);
  group(
    'link_preview/link_preview_resolver_test.dart',
    link_preview_resolver_test.main,
  );
  group('link_preview/link_preview_test.dart', link_preview_test.main);
  group(
    'link_preview/link_preview_wire_test.dart',
    link_preview_wire_test.main,
  );
  group('markdown/markdown_blocks_test.dart', markdown_blocks_test.main);
  group('markdown/markdown_codec_test.dart', markdown_codec_test.main);
  group('markdown/markdown_decode_test.dart', markdown_decode_test.main);
  group('markdown/markdown_encode_test.dart', markdown_encode_test.main);
  group('markdown/markdown_list_test.dart', markdown_list_test.main);
  group(
    'markdown/markdown_round_trip_test.dart',
    markdown_round_trip_test.main,
  );
  group(
    'markdown/markdown_username_hashtag_test.dart',
    markdown_username_hashtag_test.main,
  );
  group('media/media_countdown_test.dart', media_countdown_test.main);
  group('media/media_item_codec_test.dart', media_item_codec_test.main);
  group('media/media_item_test.dart', media_item_test.main);
  group('media/music_policy_test.dart', music_policy_test.main);
  group('media/waveform_test.dart', waveform_test.main);
  group(
    'notifications/message_notifications_test.dart',
    message_notifications_test.main,
  );
  group(
    'notifications/notice_alert_rules_test.dart',
    notice_alert_rules_test.main,
  );
  group('notifications/notice_alert_test.dart', notice_alert_test.main);
  group('notifications/notice_board_test.dart', notice_board_test.main);
  group(
    'notifications/notice_payload_codec_test.dart',
    notice_payload_codec_test.main,
  );
  group('notifications/notice_sound_test.dart', notice_sound_test.main);
  group(
    'notifications/notice_sounds_codec_test.dart',
    notice_sounds_codec_test.main,
  );
  group('notifications/notice_text_test.dart', notice_text_test.main);
  group(
    'notifications/notification_policy_test.dart',
    notification_policy_test.main,
  );
  group(
    'notifications/playable_notice_sound_test.dart',
    playable_notice_sound_test.main,
  );
  group('notifications/tone_rules_test.dart', tone_rules_test.main);
  group('pack/pack_test.dart', pack_test.main);
  group('presence/presence_test.dart', presence_test.main);
  group(
    'reactions/effective_reactions_test.dart',
    effective_reactions_test.main,
  );
  group(
    'reactions/reaction_chip_order_test.dart',
    reaction_chip_order_test.main,
  );
  group(
    'reactions/reaction_picker_sources_test.dart',
    reaction_picker_sources_test.main,
  );
  group('reactions/reaction_seams_test.dart', reaction_seams_test.main);
  group('reactions/reaction_set_codec_test.dart', reaction_set_codec_test.main);
  group(
    'reactions/reaction_strip_order_test.dart',
    reaction_strip_order_test.main,
  );
  group('reactions/reaction_tap_test.dart', reaction_tap_test.main);
  group('reactions/reaction_test.dart', reaction_test.main);
  group('rich_text/code_block_test.dart', code_block_test.main);
  group('rich_text/entity_detection_test.dart', entity_detection_test.main);
  group('rich_text/list_test.dart', list_test.main);
  group('rich_text/rich_text_edit_test.dart', rich_text_edit_test.main);
  group('rich_text/rich_text_json_test.dart', rich_text_json_test.main);
  group('rich_text/rich_text_test.dart', rich_text_test.main);
  group('rich_text/typed_markdown_test.dart', typed_markdown_test.main);
  group('rich_text/username_hashtag_test.dart', username_hashtag_test.main);
  group('store/caching_pack_source_test.dart', caching_pack_source_test.main);
  group(
    'store/deferred_recents_store_test.dart',
    deferred_recents_store_test.main,
  );
  group(
    'store/key_value_library_storage_test.dart',
    key_value_library_storage_test.main,
  );
  group(
    'store/key_value_preference_store_test.dart',
    key_value_preference_store_test.main,
  );
  group(
    'store/key_value_recents_store_test.dart',
    key_value_recents_store_test.main,
  );
  group('store/latest_map_test.dart', latest_map_test.main);
  group('store/loaded_stores_only_test.dart', loaded_stores_only_test.main);
  group(
    'store/stored_content_library_test.dart',
    stored_content_library_test.main,
  );
  group('store/write_behind_record_test.dart', write_behind_record_test.main);
  group('sync/chat_filter_test.dart', chat_filter_test.main);
  group('sync/chat_list_patch_test.dart', chat_list_patch_test.main);
  group('sync/chat_list_test.dart', chat_list_test.main);
  group('sync/chat_summary_test.dart', chat_summary_test.main);
  group('sync/content_opened_test.dart', content_opened_test.main);
  group(
    'sync/message_preview_policy_test.dart',
    message_preview_policy_test.main,
  );
  group('sync/message_preview_test.dart', message_preview_test.main);
  group('sync/sync_application_test.dart', sync_application_test.main);
  group('sync/sync_engine_test.dart', sync_engine_test.main);
  group('sync/update_batch_test.dart', update_batch_test.main);
  group(
    'testing/fake_collection_source_test.dart',
    fake_collection_source_test.main,
  );
  group(
    'testing/fake_content_library_test.dart',
    fake_content_library_test.main,
  );
  group(
    'testing/fake_content_opened_report_test.dart',
    fake_content_opened_report_test.main,
  );
  group(
    'testing/fake_content_resolver_test.dart',
    fake_content_resolver_test.main,
  );
  group('testing/fake_glyph_support_test.dart', fake_glyph_support_test.main);
  group(
    'testing/fake_key_value_store_test.dart',
    fake_key_value_store_test.main,
  );
  group('testing/fake_keyword_source_test.dart', fake_keyword_source_test.main);
  group(
    'testing/fake_library_storage_test.dart',
    fake_library_storage_test.main,
  );
  group(
    'testing/fake_link_preview_resolver_test.dart',
    fake_link_preview_resolver_test.main,
  );
  group('testing/fake_message_cache_test.dart', fake_message_cache_test.main);
  group(
    'testing/fake_notification_sink_test.dart',
    fake_notification_sink_test.main,
  );
  group('testing/fake_pack_source_test.dart', fake_pack_source_test.main);
  group(
    'testing/fake_preference_store_test.dart',
    fake_preference_store_test.main,
  );
  group('testing/fake_quiet_modes_test.dart', fake_quiet_modes_test.main);
  group('testing/fake_recents_store_test.dart', fake_recents_store_test.main);
  group('testing/fake_rich_clipboard_test.dart', fake_rich_clipboard_test.main);
  group('testing/fake_search_source_test.dart', fake_search_source_test.main);
  group('testing/fake_sync_source_test.dart', fake_sync_source_test.main);
  group('testing/fake_sync_store_test.dart', fake_sync_store_test.main);
  group('testing/fake_tone_catalog_test.dart', fake_tone_catalog_test.main);
  group('testing/fake_transcription_test.dart', fake_transcription_test.main);
  group(
    'testing/recording_diagnostics_test.dart',
    recording_diagnostics_test.main,
  );
  group('transcription/transcribed_word_test.dart', transcribed_word_test.main);
  group(
    'transcription/transcription_board_test.dart',
    transcription_board_test.main,
  );
  group(
    'transcription/transcription_policy_test.dart',
    transcription_policy_test.main,
  );
}
