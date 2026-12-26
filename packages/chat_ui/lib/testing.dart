/// Fakes for the seams of `chat_ui`.
///
/// Opt-in: production entry points never export these, and production code
/// never imports them.
library;

export 'src/testing/chat_back_surfaces_fake.dart';
export 'src/testing/chat_header_recorder.dart';
export 'src/testing/chat_read_sink_fake.dart';
export 'src/testing/chat_reading_position_store_fake.dart';
export 'src/testing/emoji_interaction_sink_fake.dart';
export 'src/testing/fake_chat_media_history.dart';
export 'src/testing/fake_chat_playback_list.dart';
export 'src/testing/fake_player_cast.dart';
export 'src/testing/fake_view_once_device.dart';
export 'src/testing/page_down_viewport_fake.dart';
export 'src/testing/view_once_device_contract.dart';
