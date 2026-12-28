import 'package:chat_ui/chat_ui.dart'
    show ViewOnceController, ViewOnceRefusal, ViewOnceRequest;
import 'package:content_model/content_model.dart' show MediaItem, MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart'
    show MediaPlaybackRefusal, MediaRunningCountdown;
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// What the rows of a chat take from what plays its voices, round videos and
/// music, beside the playback of their own scope.
abstract interface class MessageSounds {
  /// Whose looks what plays has.
  SoundPlatform get platform;

  /// A row shows [items] of the message [messageId].
  void shows(int messageId, List<MediaItem> items);

  /// Whether the message [messageId] was opened, its voice heard or its round
  /// video seen: by the user, or for one of the user's own by whom they sent it
  /// to.
  bool isOpened(int messageId);

  /// Whether the content of the message [messageId] was played once and is
  /// gone.
  bool isSpent(int messageId);

  /// The time the content of the message [messageId] still has, once what stays
  /// for some seconds was opened; null while it does not run.
  MediaRunningCountdown? countdownOf(int messageId);

  /// Plays what is played once; null where nothing here plays it.
  ViewOnceController? get once;

  /// The item [item], played once, for [once]; null for one that is gone.
  ViewOnceRequest? onceOf(MediaItemId item);

  /// [once] did not open [request], or could not go on; the chat says why.
  void onceRefused(ViewOnceRequest request, ViewOnceRefusal refusal);

  /// Tells that [isOpened], [isSpent] or [countdownOf] may answer otherwise.
  Listenable get openedChanges;

  /// A press did not play; the chat says why.
  void refused(MediaItemId item, MediaPlaybackRefusal refusal);
}
