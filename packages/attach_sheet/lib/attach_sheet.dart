/// The attach sheet: the mobile container a user picks media and files to
/// send from.
///
/// `AttachSheet.show` opens one over an `AttachSelection` from
/// `attach_model`, laid out and moved by an `AttachSheetPolicy`; the host
/// hears of it through an `AttachSheetHost`. Colours come from
/// `AttachTokens` and labels from `AttachStrings` in `chrome_foundation`.
library;

export 'src/box/confirm_box.dart';
export 'src/box/confirm_box_album.dart';
export 'src/box/confirm_box_album_drag.dart';
export 'src/box/confirm_box_controller.dart';
export 'src/box/confirm_box_edit_hint.dart';
export 'src/box/confirm_box_group.dart';
export 'src/box/confirm_box_pictures.dart';
export 'src/box/confirm_box_slots.dart';
export 'src/debug/attach_edit_op.dart';
export 'src/debug/attach_log.dart';
export 'src/debug/attach_send_op.dart';
export 'src/drop/attach_drop_overlay.dart';
export 'src/drop/attach_drop_targets.dart';
export 'src/drop/drop_content.dart';
export 'src/drop/drop_targets_session.dart';
export 'src/drop/drop_zone.dart';
export 'src/drop/drop_zone_card.dart';
export 'src/drop/drop_zone_layout.dart';
export 'src/edit/attach_draft_session.dart';
export 'src/edit/attach_edit_files.dart';
export 'src/edit/attach_edit_results.dart';
export 'src/edit/attach_editor.dart';
export 'src/edit/attach_sent_edits.dart';
export 'src/edit/attach_video_editing.dart';
export 'src/files/attach_facts_reader.dart';
export 'src/files/attach_file_selection.dart';
export 'src/files/attach_file_skin.dart';
export 'src/files/attach_work_files.dart';
export 'src/files/files_page.dart';
export 'src/files/intake_items.dart';
export 'src/gallery/attach_picker_selection.dart';
export 'src/gallery/gallery_access_state.dart' show GalleryStatePicture;
export 'src/gallery/gallery_page.dart';
export 'src/header/attach_floating_header.dart';
export 'src/header/attach_selection_header.dart';
export 'src/header/attach_selection_header_view.dart';
export 'src/host/attach_caption_dock.dart';
export 'src/host/attach_caption_popup.dart';
export 'src/host/attach_discard_question.dart';
export 'src/host/attach_sheet_host.dart';
export 'src/limits/attach_capabilities.dart';
export 'src/limits/attach_denied_page.dart';
export 'src/limits/attach_op.dart';
export 'src/limits/derive_attach_limits.dart';
export 'src/page/attach_page.dart';
export 'src/page/attach_page_scope.dart' show AttachPageScope;
export 'src/panel/attach_interaction.dart';
export 'src/panel/attach_panel.dart';
export 'src/panel/attach_send_controller.dart';
export 'src/panel/attach_timer_box.dart';
export 'src/panel/attach_timer_button.dart';
export 'src/panel/attach_timer_menu.dart';
export 'src/panel/attach_timer_range.dart';
export 'src/policy/attach_floating_header_style.dart';
export 'src/policy/attach_gallery_style.dart';
export 'src/policy/attach_panel_style.dart';
export 'src/policy/attach_selection_header_style.dart';
export 'src/policy/attach_sheet_policy.dart';
export 'src/policy/attach_tab_bar_style.dart';
export 'src/policy/attach_timer_style.dart';
export 'src/policy/confirm_box_group_styles.dart';
export 'src/policy/confirm_box_part_styles.dart';
export 'src/policy/confirm_box_shortcut.dart';
export 'src/policy/confirm_box_style.dart';
export 'src/policy/drop_targets_policy.dart';
export 'src/policy/drop_zone_policy.dart';
export 'src/policy/drop_zone_style.dart';
export 'src/prepare/attach_media_preparation.dart';
export 'src/prepare/attach_preparation.dart';
export 'src/sheet/attach_outcome.dart';
export 'src/sheet/attach_sheet.dart';
