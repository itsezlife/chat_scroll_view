import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SoundKind;
import 'package:mpx_player/mpx_player.dart';

/// A voice, a round video or a piece of music of a message, as the shared
/// player takes it.
///
/// | Item | Plays as |
/// | --- | --- |
/// | `MediaItemKind.voice` | [SoundKind.voiceMessage] |
/// | `MediaItemKind.round` | [SoundKind.roundMessage] |
/// | `MediaItemKind.audio` | [SoundKind.music] |
/// | another kind | not at all |
/// | one with a limited lifetime | not here: it is opened on a surface of its own, and no queue may come to it |
@immutable
final class ChatPlaybackEntry {
  /// The [item] of the message [messageId] in [chat]. Without an [owner] the
  /// chat is its owner.
  const ChatPlaybackEntry({
    required this.chat,
    required this.messageId,
    required this.item,
    this.isIncoming = true,
    this.isOpened = false,
    this.needsWhole = false,
    String? owner,
  }) : owner = owner ?? chat;

  // The entry a player's item was made of. The item is the player's own type
  // and says nothing of a message.
  static final Expando<ChatPlaybackEntry> _$made = Expando('playback entry');

  /// The entry [item] was made of by [toItem], or null for one that is of no
  /// chat.
  static ChatPlaybackEntry? of(PlaybackItem item) => _$made[item];

  /// The chat the message is in.
  final CachedChatId chat;

  /// The message.
  final int messageId;

  /// What plays.
  final MediaItem item;

  /// Whether someone else sent the message.
  final bool isIncoming;

  /// Whether its content was opened, here or on another device.
  final bool isOpened;

  /// Whether it plays only once its file is here whole (a chat whose content
  /// is protected, a file no player can stream).
  final bool needsWhole;

  /// What the host leaves as one (`SharedPlayer.leaveOwner`): the account and
  /// the chat. A list of its own that shows the same item, such as search
  /// results, may have an owner of its own.
  final String owner;

  /// Its name in a player: the owner and the media item id, which stay as they
  /// are while the message moves or is edited.
  PlaybackItemKey get key => PlaybackItemKey(owner, '${item.id}');

  /// What the shared player plays of it, or null when it does not
  /// ([ChatPlaybackEntry]).
  PlaybackItem? toItem() {
    if (item.lifetime.isLimited) return null;
    final (kind, mimeType) = switch (item.kind) {
      MediaItemKind.voice => (SoundKind.voiceMessage, 'audio/ogg'),
      MediaItemKind.round => (SoundKind.roundMessage, 'video/mp4'),
      MediaItemKind.audio => (SoundKind.music, 'audio/mpeg'),
      _ => (null, ''),
    };
    if (kind == null) return null;
    final made = PlaybackItem(
      key: key,
      kind: kind,
      media: item.descriptor.key.mediaKey,
      mimeType: item.descriptor.mimeType ?? mimeType,
      duration: item.descriptor.duration,
      needsWhole: needsWhole,
      isListened: !isIncoming || isOpened,
    );
    _$made[made] = this;
    return made;
  }

  /// This entry with some parts replaced.
  ChatPlaybackEntry copyWith({int? messageId, bool? isOpened}) =>
      ChatPlaybackEntry(
        chat: chat,
        messageId: messageId ?? this.messageId,
        item: item,
        isIncoming: isIncoming,
        isOpened: isOpened ?? this.isOpened,
        needsWhole: needsWhole,
        owner: owner,
      );

  @override
  bool operator ==(Object other) =>
      other is ChatPlaybackEntry &&
      other.chat == chat &&
      other.messageId == messageId &&
      other.item == item &&
      other.isIncoming == isIncoming &&
      other.isOpened == isOpened &&
      other.needsWhole == needsWhole &&
      other.owner == owner;

  @override
  int get hashCode => Object.hash(
    chat,
    messageId,
    item,
    isIncoming,
    isOpened,
    needsWhole,
    owner,
  );

  @override
  String toString() =>
      'ChatPlaybackEntry(${item.kind} of message $messageId'
      '${isOpened ? ', opened' : ''})';
}
