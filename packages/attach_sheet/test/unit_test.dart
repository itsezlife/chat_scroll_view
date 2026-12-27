/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:flutter_test/flutter_test.dart';

import 'box/attach_surface_keyboard_test.dart' as attach_surface_keyboard_test;
import 'box/confirm_box_album_test.dart' as confirm_box_album_test;
import 'box/confirm_box_edit_test.dart' as confirm_box_edit_test;
import 'box/confirm_box_facts_test.dart' as confirm_box_facts_test;
import 'box/confirm_box_golden_test.dart' as confirm_box_golden_test;
import 'box/confirm_box_host_test.dart' as confirm_box_host_test;
import 'box/confirm_box_lift_test.dart' as confirm_box_lift_test;
import 'box/confirm_box_media_test.dart' as confirm_box_media_test;
import 'box/confirm_box_rows_test.dart' as confirm_box_rows_test;
import 'box/confirm_box_send_test.dart' as confirm_box_send_test;
import 'box/confirm_box_test.dart' as confirm_box_test;
import 'drop/attach_drop_overlay_test.dart' as attach_drop_overlay_test;
import 'drop/attach_drop_targets_test.dart' as attach_drop_targets_test;
import 'drop/drop_zone_policy_test.dart' as drop_zone_policy_test;
import 'edit/attach_draft_session_test.dart' as attach_draft_session_test;
import 'edit/attach_edit_files_test.dart' as attach_edit_files_test;
import 'edit/attach_editor_test.dart' as attach_editor_test;
import 'edit/attach_sent_edits_test.dart' as attach_sent_edits_test;
import 'edit/attach_sheet_edit_test.dart' as attach_sheet_edit_test;
import 'edit/attach_video_editor_test.dart' as attach_video_editor_test;
import 'edit/moving_photo_test.dart' as moving_photo_test;
import 'files/attach_facts_reader_test.dart' as attach_facts_reader_test;
import 'files/attach_file_selection_test.dart' as attach_file_selection_test;
import 'files/attach_work_files_test.dart' as attach_work_files_test;
import 'files/files_page_test.dart' as files_page_test;
import 'files/intake_items_test.dart' as intake_items_test;
import 'gallery/gallery_access_state_test.dart' as gallery_access_state_test;
import 'gallery/gallery_banner_test.dart' as gallery_banner_test;
import 'gallery/gallery_captures_test.dart' as gallery_captures_test;
import 'gallery/gallery_hidden_cell_test.dart' as gallery_hidden_cell_test;
import 'gallery/gallery_page_test.dart' as gallery_page_test;
import 'gallery/gallery_waiting_test.dart' as gallery_waiting_test;
import 'header/attach_floating_header_test.dart' as attach_floating_header_test;
import 'header/attach_selection_header_controller_test.dart'
    as attach_selection_header_controller_test;
import 'header/gallery_selection_header_test.dart'
    as gallery_selection_header_test;
import 'limits/attach_capabilities_test.dart' as attach_capabilities_test;
import 'limits/derive_attach_limits_test.dart' as derive_attach_limits_test;
import 'page/attach_bar_inset_test.dart' as attach_bar_inset_test;
import 'page/attach_bottom_slot_test.dart' as attach_bottom_slot_test;
import 'page/attach_page_test.dart' as attach_page_test;
import 'page/attach_tab_bar_test.dart' as attach_tab_bar_test;
import 'panel/attach_album_menu_test.dart' as attach_album_menu_test;
import 'panel/attach_panel_test.dart' as attach_panel_test;
import 'panel/attach_timer_button_test.dart' as attach_timer_button_test;
import 'policy/attach_floating_header_style_test.dart'
    as attach_floating_header_style_test;
import 'policy/attach_sheet_policy_test.dart' as attach_sheet_policy_test;
import 'prepare/attach_media_preparation_test.dart'
    as attach_media_preparation_test;
import 'prepare/attach_preparation_test.dart' as attach_preparation_test;
import 'prepare/edited_video_test.dart' as edited_video_test;
import 'prepare/library_file_preparation_test.dart'
    as library_file_preparation_test;
import 'sheet/attach_sheet_android_test.dart' as attach_sheet_android_test;
import 'sheet/attach_sheet_close_input_test.dart'
    as attach_sheet_close_input_test;
import 'sheet/attach_sheet_glass_test.dart' as attach_sheet_glass_test;
import 'sheet/attach_sheet_golden_test.dart' as attach_sheet_golden_test;
import 'sheet/attach_sheet_icons_test.dart' as attach_sheet_icons_test;
import 'sheet/attach_sheet_ios_test.dart' as attach_sheet_ios_test;
import 'sheet/attach_sheet_morph_test.dart' as attach_sheet_morph_test;
import 'sheet/attach_sheet_text_test.dart' as attach_sheet_text_test;

void main() {
  group(
    'box/attach_surface_keyboard_test.dart',
    attach_surface_keyboard_test.main,
  );
  group('box/confirm_box_album_test.dart', confirm_box_album_test.main);
  group('box/confirm_box_edit_test.dart', confirm_box_edit_test.main);
  group('box/confirm_box_facts_test.dart', confirm_box_facts_test.main);
  group('box/confirm_box_golden_test.dart', confirm_box_golden_test.main);
  group('box/confirm_box_host_test.dart', confirm_box_host_test.main);
  group('box/confirm_box_lift_test.dart', confirm_box_lift_test.main);
  group('box/confirm_box_media_test.dart', confirm_box_media_test.main);
  group('box/confirm_box_rows_test.dart', confirm_box_rows_test.main);
  group('box/confirm_box_send_test.dart', confirm_box_send_test.main);
  group('box/confirm_box_test.dart', confirm_box_test.main);
  group('drop/attach_drop_overlay_test.dart', attach_drop_overlay_test.main);
  group('drop/attach_drop_targets_test.dart', attach_drop_targets_test.main);
  group('drop/drop_zone_policy_test.dart', drop_zone_policy_test.main);
  group('edit/attach_draft_session_test.dart', attach_draft_session_test.main);
  group('edit/attach_edit_files_test.dart', attach_edit_files_test.main);
  group('edit/attach_editor_test.dart', attach_editor_test.main);
  group('edit/attach_sent_edits_test.dart', attach_sent_edits_test.main);
  group('edit/attach_sheet_edit_test.dart', attach_sheet_edit_test.main);
  group('edit/attach_video_editor_test.dart', attach_video_editor_test.main);
  group('edit/moving_photo_test.dart', moving_photo_test.main);
  group('files/attach_facts_reader_test.dart', attach_facts_reader_test.main);
  group(
    'files/attach_file_selection_test.dart',
    attach_file_selection_test.main,
  );
  group('files/attach_work_files_test.dart', attach_work_files_test.main);
  group('files/files_page_test.dart', files_page_test.main);
  group('files/intake_items_test.dart', intake_items_test.main);
  group(
    'gallery/gallery_access_state_test.dart',
    gallery_access_state_test.main,
  );
  group('gallery/gallery_banner_test.dart', gallery_banner_test.main);
  group('gallery/gallery_captures_test.dart', gallery_captures_test.main);
  group('gallery/gallery_hidden_cell_test.dart', gallery_hidden_cell_test.main);
  group('gallery/gallery_page_test.dart', gallery_page_test.main);
  group('gallery/gallery_waiting_test.dart', gallery_waiting_test.main);
  group(
    'header/attach_floating_header_test.dart',
    attach_floating_header_test.main,
  );
  group(
    'header/attach_selection_header_controller_test.dart',
    attach_selection_header_controller_test.main,
  );
  group(
    'header/gallery_selection_header_test.dart',
    gallery_selection_header_test.main,
  );
  group('limits/attach_capabilities_test.dart', attach_capabilities_test.main);
  group(
    'limits/derive_attach_limits_test.dart',
    derive_attach_limits_test.main,
  );
  group('page/attach_bar_inset_test.dart', attach_bar_inset_test.main);
  group('page/attach_bottom_slot_test.dart', attach_bottom_slot_test.main);
  group('page/attach_page_test.dart', attach_page_test.main);
  group('page/attach_tab_bar_test.dart', attach_tab_bar_test.main);
  group('panel/attach_album_menu_test.dart', attach_album_menu_test.main);
  group('panel/attach_panel_test.dart', attach_panel_test.main);
  group('panel/attach_timer_button_test.dart', attach_timer_button_test.main);
  group(
    'policy/attach_floating_header_style_test.dart',
    attach_floating_header_style_test.main,
  );
  group('policy/attach_sheet_policy_test.dart', attach_sheet_policy_test.main);
  group(
    'prepare/attach_media_preparation_test.dart',
    attach_media_preparation_test.main,
  );
  group('prepare/attach_preparation_test.dart', attach_preparation_test.main);
  group('prepare/edited_video_test.dart', edited_video_test.main);
  group(
    'prepare/library_file_preparation_test.dart',
    library_file_preparation_test.main,
  );
  group('sheet/attach_sheet_android_test.dart', attach_sheet_android_test.main);
  group(
    'sheet/attach_sheet_close_input_test.dart',
    attach_sheet_close_input_test.main,
  );
  group('sheet/attach_sheet_glass_test.dart', attach_sheet_glass_test.main);
  group('sheet/attach_sheet_golden_test.dart', attach_sheet_golden_test.main);
  group('sheet/attach_sheet_icons_test.dart', attach_sheet_icons_test.main);
  group('sheet/attach_sheet_ios_test.dart', attach_sheet_ios_test.main);
  group('sheet/attach_sheet_morph_test.dart', attach_sheet_morph_test.main);
  group('sheet/attach_sheet_text_test.dart', attach_sheet_text_test.main);
}
