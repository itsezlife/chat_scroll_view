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
import 'header/chat_header_controller_test.dart'
    as header_chat_header_controller_test;
import 'header/header_tap_guard_test.dart' as header_header_tap_guard_test;
import 'interaction/emoji_interaction_batcher_test.dart'
    as interaction_emoji_interaction_batcher_test;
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
import 'presence/chat_status_subtitle_test.dart'
    as presence_chat_status_subtitle_test;
import 'presence/presence_golden_test.dart' as presence_presence_golden_test;
import 'presence/presence_strings_wording_test.dart'
    as presence_presence_strings_wording_test;
import 'presence/send_action_indicator_test.dart'
    as presence_send_action_indicator_test;

void main() {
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
  group(
    'header_chat_header_controller_test',
    header_chat_header_controller_test.main,
  );
  group('header_header_tap_guard_test', header_header_tap_guard_test.main);
  group(
    'interaction_emoji_interaction_batcher_test',
    interaction_emoji_interaction_batcher_test.main,
  );
  group(
    'message_menu/message_menu_policy_test.dart',
    message_menu_policy_test.main,
  );
}
