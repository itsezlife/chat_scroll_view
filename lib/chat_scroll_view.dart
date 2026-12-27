/// Endless, anchor-based chat viewport.
///
/// Layout fans out from `(anchorMessageId, anchorPixelOffset)` rather than a
/// global content height. Integrate by implementing [ChatDataSource] and
/// embedding [ChatScrollView].
///
/// Host-facing helpers include [ChatRowChrome] (ordered row chrome such as
/// the inline date separator, stacked above the message body),
/// [ChatMessageBody] (in-bubble content + meta last-line packing),
/// [ChatMessageChangeTransition] (edit morph: layout-final + paint deltas), and
/// [ChatBubbleMetrics] (theme + run → corner / padding resolvers).
///
/// The viewport paints and activates the links, mentions and hashtags a body
/// already carries; it never detects them. Detection is the host's step
/// (`EntityDetection` and `DetectionPolicy` in `content_model`).
///
/// A body also holds inline embeds (`ChatMarkdownBody.embedResolver`) and
/// `||spoilers||` (revealed per message through
/// [ChatSelectionController.spoilers]). A tap on a link, a mention, a hashtag
/// or an embed is its own [ChatInlineHit] kind and [ChatSelectionInteraction];
/// an embed's tap is reported only when
/// [ChatSelectionController.handlesEmbedHits] is on.
///
/// [ChatEmojiBody] is the second body: a bubble-less message of nothing but
/// emoji, a sticker or enlarged text, registered with
/// [ChatSelectionController.putNonTextBody] so a long press is message
/// selection. The sticker's tap is `ChatInlineHit.sticker`.
library;

export 'package:flutter_md/flutter_md.dart'
    show Markdown, MarkdownSelection, MarkdownPosition;

export 'src/chat_list/chat_list_actions.dart';
export 'src/chat_list/chat_list_archive.dart';
export 'src/chat_list/chat_list_commands.dart';
export 'src/chat_list/chat_list_controller.dart';
export 'src/chat_list/chat_list_data_source.dart';
export 'src/chat_list/chat_list_filter_tabs_editing.dart';
export 'src/chat_list/chat_list_local_changes.dart';
export 'src/chat_list/chat_list_motion.dart';
export 'src/chat_list/chat_list_open_guard.dart';
export 'src/chat_list/chat_list_pages.dart';
export 'src/chat_list/chat_list_row.dart';
export 'src/chat_list/chat_list_scope.dart';
export 'src/chat_list/chat_list_swipe.dart';
export 'src/chat_list/chat_list_swipe_policy.dart';
export 'src/chat_list/chat_swipe_action.dart';
export 'src/chat_scroll/animate_to_busy_policy.dart';
export 'src/chat_scroll/animate_to_disposition.dart';
export 'src/chat_scroll/animate_to_load_policy.dart';
export 'src/chat_scroll/chat_body_part_drag.dart';
export 'src/chat_scroll/chat_body_part_hold.dart';
export 'src/chat_scroll/chat_data_source.dart';
export 'src/chat_scroll/chat_day_header_delegate.dart';
export 'src/chat_scroll/chat_double_press_policy.dart';
export 'src/chat_scroll/chat_fast_scroll_target.dart';
export 'src/chat_scroll/chat_mutations.dart';
export 'src/chat_scroll/chat_overscroll_sink.dart'
    show ChatOverscrollEdges, ChatOverscrollSink;
export 'src/chat_scroll/chat_rebase_diagnostics.dart'
    show ChatRebaseOp, ChatRebaseRejection;
export 'src/chat_scroll/chat_row_chrome_delegate.dart';
export 'src/chat_scroll/chat_scroll_activity.dart'
    show ChatScrollActivityTiming;
export 'src/chat_scroll/chat_scroll_common.dart';
export 'src/chat_scroll/chat_scroll_controller.dart';
export 'src/chat_scroll/chat_scroll_events.dart';
export 'src/chat_scroll/chat_selection_allowed.dart';
export 'src/chat_scroll/chat_selection_controller.dart';
export 'src/chat_scroll/chat_selection_diagnostics.dart'
    show
        ChatBodyPartGesture,
        ChatBodyPartOutcome,
        ChatCopyPath,
        ChatDiagnosablePart,
        ChatSelectionOp;
export 'src/chat_scroll/chat_selection_interaction.dart';
export 'src/chat_scroll/chat_selection_policy.dart';
export 'src/chat_scroll/chat_self_insert_follow.dart';
export 'src/chat_scroll/chat_sender_run_layout.dart';
export 'src/chat_scroll/chat_spoiler_dust.dart';
export 'src/chat_scroll/chat_sticker_tap_policy.dart';
export 'src/chat_scroll/chat_text_body.dart' show ChatTextBody;
export 'src/chat_widgets/chat_bubble_metrics.dart';
export 'src/chat_widgets/chat_code_block_painter.dart';
export 'src/chat_widgets/chat_emoji_body.dart';
export 'src/chat_widgets/chat_emoji_geometry.dart' show ChatEmojiGeometry;
export 'src/chat_widgets/chat_emoji_policy.dart';
export 'src/chat_widgets/chat_emoji_sizes.dart';
export 'src/chat_widgets/chat_floating_header_marker.dart';
export 'src/chat_widgets/chat_keyboard_shortcuts.dart';
export 'src/chat_widgets/chat_markdown_autoscroll.dart';
export 'src/chat_widgets/chat_markdown_body.dart';
export 'src/chat_widgets/chat_media_sizes.dart';
export 'src/chat_widgets/chat_message_body.dart';
export 'src/chat_widgets/chat_message_body_layout.dart'
    show ChatMessageLastLine, ChatMetaPacking;
export 'src/chat_widgets/chat_message_change_transition.dart';
export 'src/chat_widgets/chat_message_double_press.dart';
export 'src/chat_widgets/chat_message_surface_bounds.dart';
export 'src/chat_widgets/chat_message_surface_parts.dart';
export 'src/chat_widgets/chat_message_tap_barrier.dart';
export 'src/chat_widgets/chat_message_theme.dart';
export 'src/chat_widgets/chat_plain_text_body.dart';
export 'src/chat_widgets/chat_row_chrome.dart';
export 'src/chat_widgets/chat_scroll_theme.dart';
export 'src/chat_widgets/chat_scroll_view.dart';
export 'src/chat_widgets/chat_scrollbar.dart';
export 'src/chat_widgets/chat_scrollbar_theme.dart';
export 'src/chat_widgets/chat_secondary_message_tap_scope.dart';
export 'src/chat_widgets/chat_selectable_message.dart';
export 'src/chat_widgets/chat_selection_chrome.dart';
export 'src/chat_widgets/chat_selection_metrics.dart';
export 'src/chat_widgets/chat_selection_theme.dart';
export 'src/chat_widgets/chat_smooth_contour.dart';
export 'src/chat_widgets/chat_span_feedback.dart';
export 'src/chat_widgets/chat_sticker_playback.dart';
export 'src/chat_widgets/chat_streaming_body.dart';
export 'src/chat_widgets/chat_tail_fold.dart' show ChatTailFold;
export 'src/chat_widgets/chat_tap_highlight.dart';
export 'src/chat_widgets/chat_text_underlay.dart'
    show ChatTextBoxesOf, ChatTextUnderlay;
export 'src/chat_widgets/chat_viewport_cue.dart';
export 'src/chat_widgets/message_menu/chat_message_menu.dart';
export 'src/chat_widgets/message_menu/chat_pre_ime_back.dart';
export 'src/message_cache/cached_chat_history.dart';
export 'src/message_cache/cached_chat_history_op.dart';
export 'src/presence/chat_activity_line.dart';
export 'src/presence/group_status_line.dart';
export 'src/presence/presence_wording.dart';
export 'src/presence/status_line.dart';
export 'src/reactions/reaction_chip_form.dart';
export 'src/reactions/reaction_chip_layout.dart';
export 'src/reactions/reaction_chip_policy.dart';
