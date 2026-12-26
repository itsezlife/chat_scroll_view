import 'package:content_model/content_model.dart' show MediaItem, MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart' show MediaPlaybackRefusal;

/// What the rows of a chat take from what plays its voices, round videos and
/// music, beside the playback of their own scope.
abstract interface class MessageSounds {
  /// A row shows [items] of the message [messageId].
  void shows(int messageId, List<MediaItem> items);

  /// [items] with what is known here of the user's own recordings among them.
  List<MediaItem> described(List<MediaItem> items);

  /// Whether the user opened the message [messageId]: heard its voice, saw
  /// its round video.
  bool isOpened(int messageId);

  /// Tells that [isOpened] or [described] may answer otherwise.
  Listenable get openedChanges;

  /// A press did not play; the chat says why.
  void refused(MediaItemId item, MediaPlaybackRefusal refusal);
}
