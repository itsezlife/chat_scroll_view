/// The chat's own UI over its packages, one package for all of it.
///
/// Its first part is the chat-wide media viewer: the chat's media lists
/// (`ChatMediaHistory`, read from the chat's history by
/// `ScanningChatMediaHistory` over a `ChatMessageArchive`), the gallery the
/// viewer pages through (`ChatMediaGallery`), its link to the chat's cells
/// (`ChatMediaOrigins`), and the one entry a cell's tap calls
/// (`ChatMediaViewer.open`).
///
/// A header shows the connection's status in place of its subtitle or title
/// while the app is not online (`ConnectionStatusLine`).
///
/// Presence on screen: a send action's looping mark
/// (`SendActionIndicator`) before its words (`ChatActivityText`); a chat
/// header's subtitle (`ChatStatusSubtitle`: the connection status, a send
/// action or a user's status), changing through one status line
/// (`StatusLineSwitcher`, in a `StatusLineMotion`) that the connection
/// line shares; a row's preview giving way to a send action
/// (`ChatListPreviewSwap`) and the online dot on its avatar
/// (`ChatListOnlineDot`).
///
/// A chat's source serves its history from the device's message cache first
/// and refreshes it from the server behind (`CachedChatHistory`).
///
/// The chat list's skin over the root package's chat list engine
/// (`ChatListDataSource`, `ChatListController`, the widget-free
/// `ChatListRow`): the list (`ChatListView`, rows moving as the order
/// changes, playback paused while it scrolls), the row (`ChatListCell`,
/// filled from a chat by `ChatListRowCell`), the preview line in words
/// (`ChatListPreviewLine`, drawn by `ChatListPreviewText` through the
/// markdown engine the message bodies use: prefix, thumbs, rich text, spoiler
/// dust, inline emoji, one line), in the look `ChatListCellStyle` presets.
///
/// Which gestures open the message menu, and which entries it offers per
/// message state, press, right and platform (`MessageMenuPolicy`).
///
/// A chat's picture is one widget wherever a chat shows (`ChatAvatar`): the
/// row, the header, the preview, a question about it. Which chat is the
/// user's saved one, and how pictures are drawn, the host says once
/// (`ChatIdentityScope`).
///
/// A page pushed at a tap prepares itself while its open transition waits
/// for its first frame, or a short timeout (`HeldOpen`, `HeldOpenRoute`).
///
/// A chat shown as a preview (`ChatPreviewScope`, `ChatPreviewController`)
/// builds no composer, takes no message gesture and marks nothing read
/// (`ChatReadGate`: the app shown, the route current, not in preview).
///
/// A long press on a row's avatar shows the chat in a card over the list
/// (`ChatListPreview`, on the peek core), its menu of the chat's actions
/// under it; opening it fully keeps the same screen.
///
/// A message from another chat while the app is in front shows as the
/// in-app notice banner at the top of the window (`InAppNoticeHost`, over
/// the headless `InAppNoticeController`, the look `InAppNoticeBanner`); the
/// notification rules read the chrome strings through
/// `NotificationStringsWords`.
///
/// The chat list's actions on whole chats ask before a delete
/// (`ChatDeleteDialog`, per kind of chat) and offer the mute durations
/// (`ChatMuteChoices`).
///
/// An open chat's rules come without widgets, each over a seam the host
/// fills: what was read (`ChatReadTracker`), the page-down control
/// (`PageDownController`), the back (`ChatBackLadder`), the header's modes
/// (`ChatHeaderController`) and the taps on a large emoji
/// (`EmojiInteractionBatcher`).
library;

export 'src/back/chat_back_ladder.dart';
export 'src/back/chat_back_policy.dart';
export 'src/chat_list/chat_avatar.dart';
export 'src/chat_list/chat_delete_dialog.dart';
export 'src/chat_list/chat_identity_scope.dart';
export 'src/chat_list/chat_list_archive_cell.dart';
export 'src/chat_list/chat_list_archive_help.dart';
export 'src/chat_list/chat_list_archive_pull.dart';
export 'src/chat_list/chat_list_archive_pull_op.dart';
export 'src/chat_list/chat_list_badge_strip.dart';
export 'src/chat_list/chat_list_cell.dart';
export 'src/chat_list/chat_list_cell_style.dart';
export 'src/chat_list/chat_list_check.dart';
export 'src/chat_list/chat_list_date.dart';
export 'src/chat_list/chat_list_filter_pager.dart';
export 'src/chat_list/chat_list_filter_tabs.dart';
export 'src/chat_list/chat_list_marks.dart';
export 'src/chat_list/chat_list_media_warmup.dart';
export 'src/chat_list/chat_list_online_dot.dart';
export 'src/chat_list/chat_list_presence.dart';
export 'src/chat_list/chat_list_preview.dart';
export 'src/chat_list/chat_list_preview_line.dart';
export 'src/chat_list/chat_list_preview_markdown.dart';
export 'src/chat_list/chat_list_preview_swap.dart';
export 'src/chat_list/chat_list_preview_text.dart';
export 'src/chat_list/chat_list_row_cell.dart';
export 'src/chat_list/chat_list_swipe_cell.dart';
export 'src/chat_list/chat_list_view.dart';
export 'src/chat_list/chat_mute_choices.dart';
export 'src/connection/connection_status_line.dart';
export 'src/header/chat_header_controller.dart';
export 'src/header/chat_header_state.dart';
export 'src/header/header_tap_guard.dart';
export 'src/interaction/emoji_interaction_batcher.dart';
export 'src/media_viewer/chat_media_gallery.dart';
export 'src/media_viewer/chat_media_gallery_state.dart';
export 'src/media_viewer/chat_media_history.dart';
export 'src/media_viewer/chat_media_origins.dart';
export 'src/media_viewer/chat_media_viewer.dart';
export 'src/media_viewer/chat_media_viewer_op.dart';
export 'src/media_viewer/chat_message_archive.dart';
export 'src/media_viewer/chat_viewer_chrome.dart';
export 'src/media_viewer/chat_viewer_icons.dart';
export 'src/media_viewer/chat_viewer_menu.dart';
export 'src/media_viewer/scanning_chat_media_history.dart';
export 'src/message_menu/message_menu_policy.dart';
export 'src/notice/in_app_notice_banner.dart';
export 'src/notice/in_app_notice_controller.dart';
export 'src/notice/in_app_notice_host.dart';
export 'src/notice/notification_strings_words.dart';
export 'src/open/chat_preview.dart';
export 'src/open/chat_read_gate.dart';
export 'src/open/chat_read_tracker.dart';
export 'src/open/chat_reading_position.dart';
export 'src/open/held_open.dart';
export 'src/open/held_open_policy.dart';
export 'src/open/unread_boundary_controller.dart';
export 'src/page_down/page_down_controller.dart';
export 'src/page_down/page_down_read_policy.dart';
export 'src/page_down/page_down_state.dart';
export 'src/page_down/page_down_viewport.dart';
export 'src/presence/chat_activity_text.dart';
export 'src/presence/chat_status_subtitle.dart';
export 'src/presence/presence_strings_wording.dart';
export 'src/presence/send_action_indicator.dart';
export 'src/presence/status_line_switcher.dart';
