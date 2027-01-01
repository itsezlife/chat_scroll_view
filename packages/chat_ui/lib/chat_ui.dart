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
/// Recording in a chat, with no widget: `ChatRecordController` over the app's
/// record session, which asks the `ChatRecordDesk`.
///
/// A chat's voices, round videos and music in the app's shared player: the
/// rows' playback (`ChatItemPlayback`), the queue beside a tapped item
/// (`ChatHistoryQueueSource`, `ChatListQueueSource`), what was listened to
/// (`ChatListenedSink`) and what is remembered (`ChatPlaybackStore`).
///
/// What plays once, on a surface of its own: `ViewOnceController`, by a
/// `ViewOncePolicy`, with a small player beside the shared one; its look is
/// `ViewOnceSurface`, by a `ViewOnceStyle`.
///
/// The player bar, with no widget: `PlayerBarController` over the app's shared
/// player, by a `PlayerBarPolicy`.
///
/// The full player for music, with no widget: `FullPlayerController`, its list
/// and search, by a `FullPlayerPolicy` that also chooses its form.
///
/// The sound of a chat's notices: choosing it (`SoundPickerController`, on the
/// surface `SoundPickerPresenter` opens), playing it (`ChatCues.tones`) and
/// making a tone of a message's audio (`ToneSaver`).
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
///
/// A message's reactions are chips under it (`ReactionChips`), drawn from its
/// effective reactions; what a press does is the host's.
///
/// Who chose them (`MessageReactors`, `ReactorsLists`) is a page inside the
/// message menu (`ReactorsMenuRow`, `ReactorsMenuPage`) and a popup from a
/// chip (`ReactorsPopup`).
///
/// The reactions the user has not seen (`UnreadReactionsController`) are read
/// as their messages come into view; a side control
/// (`UnreadReactionsControl`) counts them and goes to the next.
///
/// The text of a voice message or a round video (`ClipTranscription`) is
/// written on the device or by a server, by a policy
/// (`TranscriptionRoutePolicy`), and kept by the host (`TranscriptStore`).
///
/// A playing round video floats over the app while no row can show it
/// (`FloatingMediaController`, `FloatingMediaHost`, `FloatingRound`).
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
export 'src/chat_list/chat_list_filter_tabs_style.dart';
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
export 'src/chat_list/chat_list_top_fade.dart';
export 'src/chat_list/chat_list_view.dart';
export 'src/chat_list/chat_mute_choices.dart';
export 'src/connection/connection_status_line.dart';
export 'src/cue/chat_cue_policy.dart';
export 'src/cue/chat_cues.dart';
export 'src/cue/chat_ui_cues.dart';
export 'src/cue/notice_vibration.dart';
export 'src/floating/floating_media_controller.dart';
export 'src/floating/floating_media_layout.dart';
export 'src/floating/floating_media_place.dart';
export 'src/floating/floating_media_places.dart';
export 'src/floating/floating_media_places_store.dart';
export 'src/floating/floating_media_policy.dart';
export 'src/floating/floating_media_release.dart';
export 'src/floating/floating_media_rest.dart';
export 'src/floating/floating_media_state.dart';
export 'src/floating/skin/floating_media_areas.dart';
export 'src/floating/skin/floating_media_drag_motion.dart';
export 'src/floating/skin/floating_media_host.dart';
export 'src/floating/skin/floating_media_motion.dart';
export 'src/floating/skin/floating_media_passage.dart';
export 'src/floating/skin/floating_round.dart';
export 'src/floating/skin/floating_round_parts.dart';
export 'src/floating/skin/floating_round_style.dart';
export 'src/floating/skin/floating_round_surface.dart';
export 'src/full_player/full_player_controller.dart';
export 'src/full_player/full_player_policy.dart';
export 'src/full_player/full_player_seams.dart';
export 'src/full_player/full_player_state.dart';
export 'src/full_player/skin/full_player_art.dart';
export 'src/full_player/skin/full_player_buttons.dart';
export 'src/full_player/skin/full_player_controls.dart';
export 'src/full_player/skin/full_player_frames.dart';
export 'src/full_player/skin/full_player_line.dart';
export 'src/full_player/skin/full_player_panel.dart';
export 'src/full_player/skin/full_player_presenter.dart';
export 'src/full_player/skin/full_player_sheet.dart';
export 'src/full_player/skin/full_player_slots.dart';
export 'src/full_player/skin/full_player_specs.dart';
export 'src/full_player/skin/full_player_style.dart';
export 'src/full_player/skin/full_player_tracks.dart';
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
export 'src/notice/chat_notice_cue_sink.dart';
export 'src/notice/in_app_notice_banner.dart';
export 'src/notice/in_app_notice_controller.dart';
export 'src/notice/in_app_notice_host.dart';
export 'src/notice/notification_strings_words.dart';
export 'src/open/chat_opening_area.dart';
export 'src/open/chat_opening_controller.dart';
export 'src/open/chat_opening_policy.dart';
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
export 'src/playback/chat_history_queue_source.dart';
export 'src/playback/chat_item_playback.dart';
export 'src/playback/chat_list_queue_source.dart';
export 'src/playback/chat_listened_sink.dart';
export 'src/playback/chat_playback_entry.dart';
export 'src/playback/chat_playback_history.dart';
export 'src/playback/chat_playback_list.dart';
export 'src/playback/chat_playback_op.dart';
export 'src/playback/chat_playback_store.dart';
export 'src/playback/chat_volume_key_start.dart';
export 'src/player/player_bar_controller.dart';
export 'src/player/player_bar_facts.dart';
export 'src/player/player_bar_notice.dart';
export 'src/player/player_bar_policy.dart';
export 'src/player/player_bar_speed.dart';
export 'src/player/player_bar_state.dart';
export 'src/player/player_bar_text.dart';
export 'src/player/player_controls.dart';
export 'src/player/skin/player_bar_controls.dart';
export 'src/player/skin/player_bar_frames.dart';
export 'src/player/skin/player_bar_hint_view.dart';
export 'src/player/skin/player_bar_line_view.dart';
export 'src/player/skin/player_bar_opener.dart';
export 'src/player/skin/player_bar_order_button.dart';
export 'src/player/skin/player_bar_panel.dart';
export 'src/player/skin/player_bar_row.dart';
export 'src/player/skin/player_bar_shell.dart';
export 'src/player/skin/player_bar_slots.dart';
export 'src/player/skin/player_bar_specs.dart';
export 'src/player/skin/player_bar_speed_button.dart';
export 'src/player/skin/player_bar_speed_menu.dart';
export 'src/player/skin/player_bar_style.dart';
export 'src/player/skin/player_bar_swipe.dart';
export 'src/player/skin/player_bar_text_view.dart';
export 'src/player/skin/player_bar_volume_button.dart';
export 'src/player/skin/player_menu_anchor.dart';
export 'src/player/skin/player_order_menu.dart';
export 'src/player/skin/player_repeat_menu.dart';
export 'src/player/skin/player_seek_area.dart';
export 'src/player/skin/player_speed_control.dart';
export 'src/presence/chat_activity_text.dart';
export 'src/presence/chat_status_subtitle.dart';
export 'src/presence/presence_strings_wording.dart';
export 'src/presence/send_action_indicator.dart';
export 'src/presence/status_line_switcher.dart';
export 'src/raise/chat_raise_coordinator.dart';
export 'src/raise/chat_raise_policy.dart';
export 'src/reactions/chat_reactions.dart';
export 'src/reactions/quick_reaction_controller.dart';
export 'src/reactions/quick_reaction_layer.dart';
export 'src/reactions/reaction_activated_picture.dart';
export 'src/reactions/reaction_activation_motion.dart';
export 'src/reactions/reaction_chips.dart';
export 'src/reactions/reaction_chips_geometry.dart';
export 'src/reactions/reaction_flight.dart';
export 'src/reactions/reaction_flight_overlay.dart';
export 'src/reactions/reaction_flight_policy.dart';
export 'src/reactions/reaction_people_throw.dart';
export 'src/reactions/reaction_picker.dart';
export 'src/reactions/reaction_picker_layout.dart';
export 'src/reactions/reaction_picker_policy.dart';
export 'src/reactions/reaction_picture.dart';
export 'src/reactions/reaction_strip_picture.dart';
export 'src/reactions/reaction_style.dart';
export 'src/reactions/reaction_swarm.dart';
export 'src/reactions/reactions_below.dart';
export 'src/reactions/reactors_controller.dart';
export 'src/reactions/reactors_list.dart';
export 'src/reactions/reactors_menu_page.dart';
export 'src/reactions/reactors_menu_row.dart';
export 'src/reactions/reactors_people.dart';
export 'src/reactions/reactors_popup.dart';
export 'src/reactions/reactors_popup_style.dart';
export 'src/reactions/reactors_state.dart';
export 'src/reactions/unread_reactions_control.dart';
export 'src/reactions/unread_reactions_controller.dart';
export 'src/reactions/unread_reactions_policy.dart';
export 'src/reactions/unread_reactions_sight.dart';
export 'src/reactions/unread_reactions_state.dart';
export 'src/record/chat_record_controller.dart';
export 'src/record/chat_record_desk.dart';
export 'src/record/chat_record_focus.dart';
export 'src/record/chat_record_focus_policy.dart';
export 'src/record/chat_record_keys.dart';
export 'src/record/chat_record_outside.dart';
export 'src/record/chat_record_policy.dart';
export 'src/record/chat_record_press_area.dart';
export 'src/record/chat_record_state.dart';
export 'src/record/record_live_text_policy.dart';
export 'src/record/record_preview_slot.dart';
export 'src/record/record_speech_words.dart';
export 'src/record/skin/chat_record_alert.dart';
export 'src/record/skin/chat_record_button.dart';
export 'src/record/skin/chat_record_forms.dart';
export 'src/record/skin/chat_record_kind_hint.dart';
export 'src/record/skin/chat_record_kind_menu.dart';
export 'src/record/skin/chat_record_landing.dart';
export 'src/record/skin/chat_record_language_menu.dart';
export 'src/record/skin/chat_record_preview.dart';
export 'src/record/skin/chat_record_preview_row.dart';
export 'src/record/skin/chat_record_round.dart';
export 'src/record/skin/chat_record_round_preview.dart';
export 'src/record/skin/chat_record_round_skin.dart';
export 'src/record/skin/chat_record_row.dart';
export 'src/record/skin/chat_record_side_hint.dart';
export 'src/record/skin/chat_record_skin.dart';
export 'src/record/skin/chat_record_strip_wave.dart';
export 'src/record/skin/chat_record_style.dart';
export 'src/record/skin/chat_record_transcript.dart';
export 'src/record/skin/chat_record_transcript_actions.dart';
export 'src/record/skin/chat_record_trim_strip.dart';
export 'src/record/skin/record_dust.dart';
export 'src/record/skin/record_field_motion.dart';
export 'src/record/skin/record_flight.dart';
export 'src/record/skin/record_frames.dart';
export 'src/record/skin/record_light.dart';
export 'src/record/skin/record_live_wave.dart';
export 'src/record/skin/record_moment.dart';
export 'src/record/skin/record_pinch.dart';
export 'src/record/skin/record_preview_frames.dart';
export 'src/record/skin/record_preview_style.dart';
export 'src/record/skin/record_roll_text.dart';
export 'src/record/skin/record_round_frames.dart';
export 'src/record/skin/record_round_style.dart';
export 'src/record/skin/record_strip_motion.dart';
export 'src/record/skin/record_transcript.dart';
export 'src/record/skin/record_transcript_style.dart';
export 'src/record/skin/record_trim_line.dart';
export 'src/record/skin/record_wave.dart';
export 'src/sound_picker/skin/sound_picker_appear.dart';
export 'src/sound_picker/skin/sound_picker_button.dart';
export 'src/sound_picker/skin/sound_picker_colors.dart';
export 'src/sound_picker/skin/sound_picker_fold.dart';
export 'src/sound_picker/skin/sound_picker_footer.dart';
export 'src/sound_picker/skin/sound_picker_frames.dart';
export 'src/sound_picker/skin/sound_picker_header.dart';
export 'src/sound_picker/skin/sound_picker_mark.dart';
export 'src/sound_picker/skin/sound_picker_presenter.dart';
export 'src/sound_picker/skin/sound_picker_row.dart';
export 'src/sound_picker/skin/sound_picker_sections.dart';
export 'src/sound_picker/skin/sound_picker_selection_header.dart';
export 'src/sound_picker/skin/sound_picker_slots.dart';
export 'src/sound_picker/skin/sound_picker_specs.dart';
export 'src/sound_picker/skin/sound_picker_style.dart';
export 'src/sound_picker/skin/sound_picker_surface.dart';
export 'src/sound_picker/skin/sound_picker_swipe.dart';
export 'src/sound_picker/skin/sound_picker_volume.dart';
export 'src/sound_picker/skin/sound_picker_words.dart';
export 'src/sound_picker/sound_picker_actions.dart';
export 'src/sound_picker/sound_picker_controller.dart';
export 'src/sound_picker/sound_picker_events.dart';
export 'src/sound_picker/sound_picker_policy.dart';
export 'src/sound_picker/sound_picker_scope.dart';
export 'src/sound_picker/sound_picker_state.dart';
export 'src/sound_picker/tone_saver.dart';
export 'src/speech_settings/skin/speech_language_control.dart';
export 'src/speech_settings/skin/speech_language_tile.dart';
export 'src/speech_settings/skin/speech_privacy_frame.dart';
export 'src/speech_settings/skin/speech_privacy_picture.dart';
export 'src/speech_settings/skin/speech_privacy_surface.dart';
export 'src/speech_settings/skin/speech_settings_rows.dart';
export 'src/speech_settings/skin/speech_settings_sections.dart';
export 'src/speech_settings/skin/speech_settings_slots.dart';
export 'src/speech_settings/skin/speech_settings_style.dart';
export 'src/speech_settings/speech_language_row.dart';
export 'src/speech_settings/speech_privacy.dart';
export 'src/speech_settings/speech_settings_controller.dart';
export 'src/speech_settings/speech_settings_policy.dart';
export 'src/speech_settings/speech_settings_state.dart';
export 'src/transcription/clip_transcription.dart';
export 'src/transcription/clip_transcription_op.dart';
export 'src/transcription/transcript_store.dart';
export 'src/transcription/transcription_route_policy.dart';
export 'src/view_once/media_deadlines.dart';
export 'src/view_once/message_row_form.dart';
export 'src/view_once/skin/spent_media_line.dart';
export 'src/view_once/skin/spent_media_row.dart';
export 'src/view_once/skin/view_once_burn.dart';
export 'src/view_once/skin/view_once_button.dart';
export 'src/view_once/skin/view_once_control.dart';
export 'src/view_once/skin/view_once_dust.dart';
export 'src/view_once/skin/view_once_dust_view.dart';
export 'src/view_once/skin/view_once_flame.dart';
export 'src/view_once/skin/view_once_frame.dart';
export 'src/view_once/skin/view_once_hint.dart';
export 'src/view_once/skin/view_once_media.dart';
export 'src/view_once/skin/view_once_picture_row.dart' show ViewOncePictureRow;
export 'src/view_once/skin/view_once_picture_surface.dart';
export 'src/view_once/skin/view_once_ring.dart';
export 'src/view_once/skin/view_once_round.dart';
export 'src/view_once/skin/view_once_round_cover.dart';
export 'src/view_once/skin/view_once_round_line.dart';
export 'src/view_once/skin/view_once_round_row.dart';
export 'src/view_once/skin/view_once_row.dart';
export 'src/view_once/skin/view_once_scope.dart';
export 'src/view_once/skin/view_once_seal.dart';
export 'src/view_once/skin/view_once_slots.dart';
export 'src/view_once/skin/view_once_style.dart';
export 'src/view_once/skin/view_once_surface.dart';
export 'src/view_once/skin/view_once_waveform.dart';
export 'src/view_once/spent_media_words.dart';
export 'src/view_once/standalone_sender_run_layout.dart';
export 'src/view_once/view_once_controller.dart';
export 'src/view_once/view_once_playback.dart';
export 'src/view_once/view_once_policy.dart';
export 'src/view_once/view_once_request.dart';
export 'src/view_once/view_once_seams.dart';
export 'src/view_once/view_once_state.dart';
