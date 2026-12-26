/// Fakes and contract suites for the seams of `content_model`.
///
/// Opt-in: production entry points never export these, and production code
/// never imports them. Hosts and adapter packages run the `run...Contract`
/// suites against their own implementations and use the fakes in their tests.
library;

export 'src/testing/collection_source_contract.dart';
export 'src/testing/content_library_contract.dart';
export 'src/testing/content_opened_report_contract.dart';
export 'src/testing/content_resolver_contract.dart';
export 'src/testing/english_notice_strings.dart';
export 'src/testing/fake_collection_source.dart';
export 'src/testing/fake_content_library.dart';
export 'src/testing/fake_content_opened_report.dart';
export 'src/testing/fake_content_resolver.dart';
export 'src/testing/fake_glyph_support.dart';
export 'src/testing/fake_key_value_store.dart';
export 'src/testing/fake_keyword_source.dart';
export 'src/testing/fake_library_storage.dart';
export 'src/testing/fake_link_preview_resolver.dart';
export 'src/testing/fake_message_cache.dart';
export 'src/testing/fake_notification_sink.dart';
export 'src/testing/fake_pack_source.dart';
export 'src/testing/fake_pages.dart';
export 'src/testing/fake_preference_store.dart';
export 'src/testing/fake_presence_source.dart';
export 'src/testing/fake_push_registry.dart';
export 'src/testing/fake_quiet_modes.dart';
export 'src/testing/fake_reaction_set.dart';
export 'src/testing/fake_reactors_source.dart';
export 'src/testing/fake_recents_store.dart';
export 'src/testing/fake_rich_clipboard.dart';
export 'src/testing/fake_search_source.dart';
export 'src/testing/fake_sync_source.dart';
export 'src/testing/fake_sync_store.dart';
export 'src/testing/fake_tone_catalog.dart';
export 'src/testing/fake_transcription.dart';
export 'src/testing/fake_unread_reactions_source.dart';
export 'src/testing/glyph_support_contract.dart';
export 'src/testing/key_value_store_contract.dart';
export 'src/testing/keyword_source_contract.dart';
export 'src/testing/library_storage_contract.dart';
export 'src/testing/link_preview_resolver_contract.dart';
export 'src/testing/media_item_fixtures.dart';
export 'src/testing/message_cache_contract.dart';
export 'src/testing/notification_sink_contract.dart';
export 'src/testing/pack_source_contract.dart';
export 'src/testing/preference_store_contract.dart';
export 'src/testing/presence_source_contract.dart';
export 'src/testing/quiet_modes_contract.dart';
export 'src/testing/reaction_set_contract.dart';
export 'src/testing/reactors_source_contract.dart';
export 'src/testing/recents_store_contract.dart';
export 'src/testing/recording_diagnostics.dart';
export 'src/testing/rich_clipboard_contract.dart';
export 'src/testing/search_source_contract.dart';
export 'src/testing/sync_source_contract.dart';
export 'src/testing/sync_store_contract.dart';
export 'src/testing/tone_catalog_contract.dart';
export 'src/testing/transcription_contract.dart';
export 'src/testing/unread_reactions_source_contract.dart';
