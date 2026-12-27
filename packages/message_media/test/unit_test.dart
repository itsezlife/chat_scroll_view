/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:flutter_test/flutter_test.dart';

import 'bubble/media_bubble_composition_test.dart'
    as bubble_media_bubble_composition_test;
import 'bubble/media_row_room_test.dart' as bubble_media_row_room_test;
import 'bubble/message_media_bubble_layout_test.dart'
    as bubble_message_media_bubble_layout_test;
import 'chrome/media_cell_chrome_test.dart' as chrome_media_cell_chrome_test;
import 'chrome/media_cell_states_test.dart' as chrome_media_cell_states_test;
import 'chrome/media_chrome_rules_test.dart' as chrome_media_chrome_rules_test;
import 'chrome/media_countdown_ring_test.dart'
    as chrome_media_countdown_ring_test;
import 'chrome/media_sparks_test.dart' as chrome_media_sparks_test;
import 'chrome/media_spoiler_cover_test.dart'
    as chrome_media_spoiler_cover_test;
import 'chrome/media_veil_test.dart' as chrome_media_veil_test;
import 'chrome/media_watch_bar_test.dart' as chrome_media_watch_bar_test;
import 'diagnostics/media_trace_test.dart' as diagnostics_media_trace_test;
import 'gesture/media_audio_row_gestures_test.dart'
    as gesture_media_audio_row_gestures_test;
import 'gesture/media_gesture_rules_test.dart'
    as gesture_media_gesture_rules_test;
import 'gesture/media_gestures_test.dart' as gesture_media_gestures_test;
import 'gesture/media_round_gestures_test.dart'
    as gesture_media_round_gestures_test;
import 'gesture/media_row_seek_test.dart' as gesture_media_row_seek_test;
import 'gesture/media_transcript_test.dart' as gesture_media_transcript_test;
import 'gesture/media_voice_row_gestures_test.dart'
    as gesture_media_voice_row_gestures_test;
import 'goldens/media_audio_row_golden_test.dart'
    as goldens_media_audio_row_golden_test;
import 'goldens/media_geometry_golden_test.dart'
    as goldens_media_geometry_golden_test;
import 'goldens/media_voice_row_golden_test.dart'
    as goldens_media_voice_row_golden_test;
import 'goldens/message_media_view_golden_test.dart'
    as goldens_message_media_view_golden_test;
import 'grouped_messages_calculate_test.dart'
    as grouped_messages_calculate_test;
import 'media_item_keying_test.dart' as media_item_keying_test;
import 'message_media_hit_part_test.dart' as message_media_hit_part_test;
import 'message_media_state_test.dart' as message_media_state_test;
import 'mosaic_layout_test.dart' as mosaic_layout_test;
import 'motion/media_level_blobs_test.dart' as motion_media_level_blobs_test;
import 'motion/media_outline_run_test.dart' as motion_media_outline_run_test;
import 'motion/media_play_morph_test.dart' as motion_media_play_morph_test;
import 'motion/media_round_motion_test.dart' as motion_media_round_motion_test;
import 'motion/media_round_wait_test.dart' as motion_media_round_wait_test;
import 'motion/media_waveform_frame_test.dart'
    as motion_media_waveform_frame_test;
import 'outgoing/media_outgoing_test.dart' as outgoing_media_outgoing_test;
import 'outgoing/send_flight_policy_test.dart' as send_flight_policy_test;
import 'paint/link_preview_card_test.dart' as paint_link_preview_card_test;
import 'paint/media_audio_row_cell_test.dart'
    as paint_media_audio_row_cell_test;
import 'paint/media_level_view_test.dart' as paint_media_level_view_test;
import 'paint/media_round_cell_test.dart' as paint_media_round_cell_test;
import 'paint/media_round_painters_test.dart'
    as paint_media_round_painters_test;
import 'paint/media_row_cell_test.dart' as paint_media_row_cell_test;
import 'paint/media_voice_row_cell_test.dart'
    as paint_media_voice_row_cell_test;
import 'paint/message_media_view_test.dart' as paint_message_media_view_test;
import 'playback/media_item_playback_test.dart'
    as playback_media_item_playback_test;
import 'playback/media_playing_builder_test.dart'
    as playback_media_playing_builder_test;
import 'playback/media_round_scan_test.dart' as playback_media_round_scan_test;
import 'playback/media_row_pictures_test.dart'
    as playback_media_row_pictures_test;
import 'policy/desktop_mosaic_algorithm_test.dart'
    as policy_desktop_mosaic_algorithm_test;
import 'policy/grouped_mosaic_algorithm_test.dart'
    as policy_grouped_mosaic_algorithm_test;
import 'policy/ios_mosaic_algorithm_test.dart'
    as policy_ios_mosaic_algorithm_test;
import 'policy/link_preview_card_policy_test.dart'
    as policy_link_preview_card_policy_test;
import 'policy/media_box_sizing_test.dart' as policy_media_box_sizing_test;
import 'policy/media_corner_policy_test.dart'
    as policy_media_corner_policy_test;
import 'policy/media_file_stack_policy_test.dart'
    as policy_media_file_stack_policy_test;
import 'policy/media_layout_policy_test.dart'
    as policy_media_layout_policy_test;
import 'policy/media_round_layout_test.dart' as policy_media_round_layout_test;
import 'policy/media_transcript_time_test.dart'
    as policy_media_transcript_time_test;
import 'policy/message_media_policy_test.dart'
    as policy_message_media_policy_test;
import 'policy/row/media_row_policy_test.dart'
    as policy_row_media_row_policy_test;
import 'policy/row/media_volume_start_test.dart'
    as policy_row_media_volume_start_test;
import 'single_media_layout_test.dart' as single_media_layout_test;
import 'transition/media_layout_lerp_test.dart'
    as transition_media_layout_lerp_test;
import 'transition/media_layout_transition_test.dart'
    as transition_media_layout_transition_test;
import 'transition/media_round_transition_test.dart'
    as transition_media_round_transition_test;
import 'transition/message_media_transition_test.dart'
    as transition_message_media_transition_test;
import 'web/message_media_web_test.dart' as web_message_media_web_test;

void main() {
  group(
    'bubble/media_bubble_composition_test',
    bubble_media_bubble_composition_test.main,
  );
  group('bubble/media_row_room_test', bubble_media_row_room_test.main);
  group(
    'bubble/message_media_bubble_layout_test',
    bubble_message_media_bubble_layout_test.main,
  );
  group('chrome/media_cell_chrome_test', chrome_media_cell_chrome_test.main);
  group('chrome/media_cell_states_test', chrome_media_cell_states_test.main);
  group('chrome/media_chrome_rules_test', chrome_media_chrome_rules_test.main);
  group(
    'chrome/media_countdown_ring_test',
    chrome_media_countdown_ring_test.main,
  );
  group('chrome/media_sparks_test', chrome_media_sparks_test.main);
  group(
    'chrome/media_spoiler_cover_test',
    chrome_media_spoiler_cover_test.main,
  );
  group('chrome/media_veil_test', chrome_media_veil_test.main);
  group('chrome/media_watch_bar_test', chrome_media_watch_bar_test.main);
  group('diagnostics/media_trace_test', diagnostics_media_trace_test.main);
  group(
    'gesture/media_audio_row_gestures_test',
    gesture_media_audio_row_gestures_test.main,
  );
  group(
    'gesture/media_gesture_rules_test',
    gesture_media_gesture_rules_test.main,
  );
  group('gesture/media_gestures_test', gesture_media_gestures_test.main);
  group(
    'gesture/media_round_gestures_test',
    gesture_media_round_gestures_test.main,
  );
  group('gesture/media_row_seek_test', gesture_media_row_seek_test.main);
  group('gesture/media_transcript_test', gesture_media_transcript_test.main);
  group(
    'gesture/media_voice_row_gestures_test',
    gesture_media_voice_row_gestures_test.main,
  );
  group(
    'goldens/media_audio_row_golden_test',
    goldens_media_audio_row_golden_test.main,
  );
  group(
    'goldens/media_geometry_golden_test',
    goldens_media_geometry_golden_test.main,
  );
  group(
    'goldens/media_voice_row_golden_test',
    goldens_media_voice_row_golden_test.main,
  );
  group(
    'goldens/message_media_view_golden_test',
    goldens_message_media_view_golden_test.main,
  );
  group(
    'grouped_messages_calculate_test',
    grouped_messages_calculate_test.main,
  );
  group('media_item_keying_test', media_item_keying_test.main);
  group('message_media_hit_part_test', message_media_hit_part_test.main);
  group('message_media_state_test', message_media_state_test.main);
  group('mosaic_layout_test', mosaic_layout_test.main);
  group('motion/media_level_blobs_test', motion_media_level_blobs_test.main);
  group('motion/media_outline_run_test', motion_media_outline_run_test.main);
  group('motion/media_play_morph_test', motion_media_play_morph_test.main);
  group('motion/media_round_motion_test', motion_media_round_motion_test.main);
  group('motion/media_round_wait_test', motion_media_round_wait_test.main);
  group(
    'motion/media_waveform_frame_test',
    motion_media_waveform_frame_test.main,
  );
  group('outgoing/media_outgoing_test', outgoing_media_outgoing_test.main);
  group('outgoing/send_flight_policy_test', send_flight_policy_test.main);
  group('paint/link_preview_card_test', paint_link_preview_card_test.main);
  group(
    'paint/media_audio_row_cell_test',
    paint_media_audio_row_cell_test.main,
  );
  group('paint/media_level_view_test', paint_media_level_view_test.main);
  group('paint/media_round_cell_test', paint_media_round_cell_test.main);
  group(
    'paint/media_round_painters_test',
    paint_media_round_painters_test.main,
  );
  group('paint/media_row_cell_test', paint_media_row_cell_test.main);
  group(
    'paint/media_voice_row_cell_test',
    paint_media_voice_row_cell_test.main,
  );
  group('paint/message_media_view_test', paint_message_media_view_test.main);
  group(
    'playback/media_item_playback_test',
    playback_media_item_playback_test.main,
  );
  group(
    'playback/media_playing_builder_test',
    playback_media_playing_builder_test.main,
  );
  group('playback/media_round_scan_test', playback_media_round_scan_test.main);
  group(
    'playback/media_row_pictures_test',
    playback_media_row_pictures_test.main,
  );
  group(
    'policy/desktop_mosaic_algorithm_test',
    policy_desktop_mosaic_algorithm_test.main,
  );
  group(
    'policy/grouped_mosaic_algorithm_test',
    policy_grouped_mosaic_algorithm_test.main,
  );
  group(
    'policy/ios_mosaic_algorithm_test',
    policy_ios_mosaic_algorithm_test.main,
  );
  group(
    'policy/link_preview_card_policy_test',
    policy_link_preview_card_policy_test.main,
  );
  group('policy/media_box_sizing_test', policy_media_box_sizing_test.main);
  group(
    'policy/media_corner_policy_test',
    policy_media_corner_policy_test.main,
  );
  group(
    'policy/media_file_stack_policy_test',
    policy_media_file_stack_policy_test.main,
  );
  group(
    'policy/media_layout_policy_test',
    policy_media_layout_policy_test.main,
  );
  group('policy/media_round_layout_test', policy_media_round_layout_test.main);
  group(
    'policy/media_transcript_time_test',
    policy_media_transcript_time_test.main,
  );
  group(
    'policy/message_media_policy_test',
    policy_message_media_policy_test.main,
  );
  group(
    'policy/row/media_row_policy_test',
    policy_row_media_row_policy_test.main,
  );
  group(
    'policy/row/media_volume_start_test',
    policy_row_media_volume_start_test.main,
  );
  group('single_media_layout_test', single_media_layout_test.main);
  group(
    'transition/media_layout_lerp_test',
    transition_media_layout_lerp_test.main,
  );
  group(
    'transition/media_layout_transition_test',
    transition_media_layout_transition_test.main,
  );
  group(
    'transition/media_round_transition_test',
    transition_media_round_transition_test.main,
  );
  group(
    'transition/message_media_transition_test',
    transition_message_media_transition_test.main,
  );
  group('web/message_media_web_test', web_message_media_web_test.main);
}
