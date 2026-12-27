/// Message media display: the message media policy that lays a message's
/// media items out into blocks, and the geometry it is built on.
///
/// Owns: [MessageMediaPolicy] and its layout step ([MediaLayoutStep], the
/// default [MediaLayoutPolicy] with its box sizing, mosaic algorithm slot,
/// fit modes and file stack [MediaFileStackPolicy]), the [MediaLayout] value it returns (blocks of cells keyed
/// by `MediaItemId`, each corner's radius resolved by [MediaCornerPolicy]),
/// its paint step ([MessageMediaView] and the replaceable
/// [MediaCellBuilders], drawing through the asset pipeline, and the
/// [MediaChromeSlots] over them: the time pill's rect, the info badge, the
/// status control, the spoiler and its reveal, the options affordance, the
/// watch bar [MediaWatchBarStyle]), the
/// geometry
/// under it (the single box size
/// [SingleMediaLayout.compute], the default mosaic [GroupedMessages] and
/// [MosaicLayout], [MediaLayoutMetrics]), what a chat's items remember while
/// it is open ([MessageMediaState]), and the part a body part hit is on
/// ([MessageMediaHitPart]) with what a tap on it does ([MediaGesturePolicy],
/// [MediaViewerRequest]) and the per-item actions protection allows
/// ([MediaItemAction.allowedItemActions]), and how a change of the layout animates
/// ([MediaLayout.lerp], [MediaTransitionPolicy] and the per-message clock
/// [MessageMediaTransition]), and the optional bubble content around it
/// ([MessageMediaBubbleLayout] with its [MediaBubbleComposition]: caption,
/// header and time placed by `invertMedia`, the caption's width metrics from
/// [MediaCaptionWidthPolicy]), and what an outgoing message's media shows
/// ([MediaSendState]: uploads on the status control, the [MediaSentCheck],
/// the item's cross, and the iOS [MediaSendFlightPolicy] from the send
/// origin).
library;

export 'src/bubble/media_bubble_composition.dart';
export 'src/bubble/media_bubble_geometry.dart';
export 'src/bubble/media_bubble_outline.dart';
export 'src/bubble/media_row_room.dart' hide MediaBubbleContent;
export 'src/bubble/message_media_bubble_layout.dart';
export 'src/chrome/media_baked_blur.dart';
export 'src/chrome/media_cell_chrome.dart' show MediaControlsScope;
export 'src/chrome/media_chrome_slots.dart';
export 'src/chrome/media_countdown_ring.dart';
export 'src/chrome/media_cover_fade.dart';
export 'src/chrome/media_options_affordance.dart';
export 'src/chrome/media_sparks.dart';
export 'src/chrome/media_spoiler_cover.dart';
export 'src/chrome/media_spoiler_look.dart';
export 'src/chrome/media_spoiler_particles.dart';
export 'src/chrome/media_spoiler_quality.dart';
export 'src/chrome/media_spoiler_reveal.dart';
export 'src/chrome/media_time_pill.dart';
export 'src/chrome/media_veil.dart';
export 'src/chrome/media_viewer_fade.dart';
export 'src/chrome/media_watch_bar.dart';
export 'src/diagnostics/link_preview_card_op.dart';
export 'src/diagnostics/media_op.dart';
export 'src/gesture/media_gesture_policy.dart';
export 'src/gesture/media_item_action.dart';
export 'src/gesture/media_viewer_request.dart';
export 'src/grouped_message_position.dart';
export 'src/grouped_messages.dart';
export 'src/layout/link_preview_card.dart';
export 'src/layout/media_corner_radii.dart';
export 'src/layout/media_file_row.dart';
export 'src/layout/media_layout.dart';
export 'src/layout/media_layout_input.dart';
export 'src/layout/media_layout_text.dart';
export 'src/layout/media_round_geometry.dart';
export 'src/layout/media_transcript.dart';
export 'src/layout/media_voice_parts.dart';
export 'src/media_layout_metrics.dart';
export 'src/message_media_hit_part.dart';
export 'src/mosaic_layout.dart';
export 'src/motion/media_level_blobs.dart';
export 'src/motion/media_outline_run.dart';
export 'src/motion/media_play_morph.dart';
export 'src/motion/media_round_motion.dart';
export 'src/motion/media_round_wait.dart';
export 'src/motion/media_waveform_frame.dart';
export 'src/outgoing/media_send_flight_policy.dart';
export 'src/outgoing/media_send_state.dart';
export 'src/outgoing/media_sent_check.dart';
export 'src/outgoing/send_flight_policy.dart';
export 'src/outgoing/send_flight_scope.dart';
export 'src/paint/link_preview_card_view.dart' show LinkPreviewCardColors;
export 'src/paint/media_audio_row_cell.dart';
export 'src/paint/media_box_cell.dart';
export 'src/paint/media_cell_builders.dart';
export 'src/paint/media_file_disc.dart';
export 'src/paint/media_picture_view.dart' show MediaPictureView;
export 'src/paint/media_round_cell.dart';
export 'src/paint/media_round_clock.dart';
export 'src/paint/media_round_scan_view.dart';
export 'src/paint/media_row_cell.dart';
export 'src/paint/media_row_hold.dart';
export 'src/paint/media_seek_bar.dart';
export 'src/paint/media_transcript_button.dart';
export 'src/paint/media_voice_row_cell.dart';
export 'src/paint/media_waveform_view.dart';
export 'src/paint/message_media_body.dart'
    show LinkPreviewActivated, MediaChromeHitTest, MediaPlaybackRefused;
export 'src/paint/message_media_view.dart';
export 'src/paint/middle_elided_text.dart';
export 'src/playback/media_item_playback.dart';
export 'src/playback/media_playback_level.dart';
export 'src/playback/media_playback_state.dart';
export 'src/playback/media_playing_builder.dart';
export 'src/playback/media_round_scan_session.dart';
export 'src/playback/media_row_pictures.dart';
export 'src/policy/desktop_mosaic_algorithm.dart';
export 'src/policy/ios_mosaic_algorithm.dart';
export 'src/policy/link_preview_card_policy.dart';
export 'src/policy/media_autoplay_policy.dart';
export 'src/policy/media_box_sizing.dart';
export 'src/policy/media_caption_width_policy.dart';
export 'src/policy/media_corner_policy.dart';
export 'src/policy/media_file_stack_policy.dart';
export 'src/policy/media_file_text.dart';
export 'src/policy/media_layout_policy.dart';
export 'src/policy/message_media_policy.dart';
export 'src/policy/mosaic_algorithm.dart';
export 'src/policy/row/media_audio_row_look.dart';
export 'src/policy/row/media_audio_row_policy.dart';
export 'src/policy/row/media_round_ring_look.dart';
export 'src/policy/row/media_round_row_look.dart';
export 'src/policy/row/media_round_row_policy.dart';
export 'src/policy/row/media_round_row_slots.dart';
export 'src/policy/row/media_round_scan.dart';
export 'src/policy/row/media_row_clock.dart';
export 'src/policy/row/media_row_policy.dart';
export 'src/policy/row/media_row_seek.dart';
export 'src/policy/row/media_row_speed.dart';
export 'src/policy/row/media_transcript_look.dart';
export 'src/policy/row/media_voice_row_look.dart';
export 'src/policy/row/media_voice_row_policy.dart';
export 'src/policy/row/media_voice_row_slots.dart';
export 'src/policy/row/media_volume_start.dart';
export 'src/single_media_layout.dart';
export 'src/state/media_state_op.dart';
export 'src/state/media_transcripts.dart';
export 'src/state/message_media_state.dart' hide MediaStartLookup;
export 'src/state/message_media_state_scope.dart';
export 'src/transition/media_layout_transition.dart';
export 'src/transition/media_transition_policy.dart';
export 'src/transition/message_media_transition.dart';
