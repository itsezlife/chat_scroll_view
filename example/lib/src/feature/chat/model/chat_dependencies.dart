import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_lab.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_transcription.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_stores.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/attach_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/app_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/device_files.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:flutter/foundation.dart' show immutable;
import 'package:mpx_core/mpx_core.dart' show MediaKey;

/// What an open chat takes from the app: the same for every chat, and left
/// as it was found when the chat closes.
@immutable
final class ChatDependencies {
  /// The chat's dependencies.
  const ChatDependencies({
    required this.account,
    required this.notifications,
    required this.audio,
    required this.playback,
    required this.transcription,
    required this.speech,
    required this.recording,
    required this.stores,
    required this.reactions,
    required this.composer,
    required this.attach,
    required this.pictures,
    required this.files,
    required this.assets,
    required this.warmPreviews,
    required this.journal,
    required this.messageLengthMax,
    required this.resolveHistoryLinkPreviews,
    this.lab = AppLab.none,
  });

  /// The account the chat is of.
  final Account account;

  /// Where a chat being read takes its notices off.
  final NotificationsGroup notifications;

  /// The app's sound: the phone at the ear and its volume keys.
  final AppAudio audio;

  /// What plays the chats' voices, round videos and music.
  final AppPlayback playback;

  /// The words of the chats' voices and round videos.
  final AppTranscription transcription;

  /// Where the user gets what those words need.
  final AppSpeech speech;

  /// The app's one recorder.
  final AppRecording recording;

  /// The reading positions, the drafts and how messages look.
  final ChatStores stores;

  /// The reactions there are, and what draws each.
  final AppReactionSet reactions;

  /// What the composer and its panel take.
  final ComposerDependencies composer;

  /// What attaching takes.
  final AttachDependencies attach;

  /// How the user makes a sticker, in the media editor.
  final AppPictures pictures;

  /// How the chat's media and files leave for the device.
  final DeviceFiles files;

  /// The asset cache the bodies draw through.
  final ContentAssetScope assets;

  /// Decodes the previews of the media under the keys given ahead of their
  /// cells and answers how many are decoded: called for the window the chat
  /// opens at.
  final Future<int> Function(Iterable<MediaKey> keys) warmPreviews;

  /// The events the chat's Logs show.
  final DiagnosticsJournal journal;

  /// The longest text a message may have.
  final int messageLengthMax;

  /// Whether a message that came without a page has its links looked up.
  final bool resolveHistoryLinkPreviews;

  /// The lab's part of the chat's seams.
  final AppLab lab;
}
