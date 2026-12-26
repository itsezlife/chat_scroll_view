import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:collection/collection.dart' show MapEquality;
import 'package:meta/meta.dart';

/// What a server lets the user do in one chat, as the server says it: what is
/// denied and why, and the server's own limits.
///
/// It is no answer to "may this be sent now" yet: that also takes what the
/// app knows (the chat's kind, the clock, the longest message it sends), and
/// is [resolve]'s.
@immutable
final class ChatRights {
  /// The rights the server told; what it did not say denies nothing.
  const ChatRights({
    this.member = true,
    this.writes,
    this.media = const {},
    this.stickers,
    this.fileSize,
    this.editsEveryMessage = false,
  });

  /// The rights of a user no longer in the chat: they left it, or were taken
  /// out of it.
  const ChatRights.removed() : this(member: false);

  /// The tag of the write access in a chat the user is no longer in
  /// ([WriteAccess.custom]).
  static const String removedAccess = 'removed';

  /// Whether the user is in the chat. A direct chat has no one to leave: it
  /// is written in again after it was deleted.
  final bool member;

  /// Whether the user posts in the chat at all; one who does not reads it.
  /// Null where the server does not say: the chat's kind does then.
  final bool? writes;

  /// The kinds of media the user may not send, each with why.
  final Map<MediaKind, DenialReason> media;

  /// Why the user may send no stickers; null where they may.
  final DenialReason? stickers;

  /// The longest file the server takes, in bytes; null for any.
  final int? fileSize;

  /// Whether every message may be edited, whoever sent it and however old;
  /// else the user's own, for a time.
  final bool editsEveryMessage;

  /// What the user may do at [now] in a chat of [kind], messages held to
  /// [messageLength] code points and a member to [slowMode] between two
  /// sends.
  ///
  /// A group or a channel the user is no longer in is neither written in nor
  /// edited.
  ///
  /// Where the server does not say whether the user writes, a channel is
  /// read and every other chat written in. A restriction until a date that
  /// has come denies nothing. Captions and albums keep the packages' limits.
  ChatCapabilities resolve(
    DateTime now, {
    required ChatDeliveryKind kind,
    required int messageLength,
    Duration? slowMode,
  }) {
    if (!member) {
      switch (kind) {
        case ChatDeliveryKind.group || ChatDeliveryKind.channel:
          return _removed(messageLength);
        case ChatDeliveryKind.privateChat || ChatDeliveryKind.savedMessages:
          break;
      }
    }
    final denied = {
      for (final MapEntry(key: kind, value: reason) in media.entries)
        kind: ?_at(now, reason),
    };
    return ChatCapabilities(
      writeAccess: writes ?? kind != ChatDeliveryKind.channel
          ? const WriteAccess.canWrite()
          : const WriteAccess.readOnly(),
      sending: SendingCapabilities(
        media: SendableMedia(
          allowed: MediaKindSet.all.without(
            MediaKindSet.of(denied.keys.toSet()),
          ),
          denials: denied,
        ),
        stickers: switch (_at(now, stickers)) {
          final reason? => Capability.denied(reason),
          null => const Capability.allowed(),
        },
      ),
      slowMode: switch (slowMode) {
        final interval? => SlowMode.active(interval: interval),
        null => SlowMode.none,
      },
      limits: ChatLimits(messageLength: messageLength, fileSize: fileSize),
      editing: editsEveryMessage
          ? EditingCapabilities.unrestricted
          : const EditingCapabilities(),
    );
  }

  static ChatCapabilities _removed(int messageLength) {
    const access = WriteAccess.custom(removedAccess);
    const denied = Capability.denied(DenialReason.noWriteAccess(access));
    return ChatCapabilities(
      writeAccess: access,
      limits: ChatLimits(messageLength: messageLength),
      editing: const EditingCapabilities(text: denied, media: denied),
    );
  }

  // The reason as it stands at [now], its date in the user's own time; null
  // once it is over.
  static DenialReason? _at(DateTime now, DenialReason? reason) =>
      switch (reason) {
        DenialReason$Restricted(:final until?) =>
          now.isBefore(until)
              ? DenialReason.restricted(until: until.toLocal())
              : null,
        _ => reason,
      };

  static const MapEquality<MediaKind, DenialReason> _mediaEquality =
      MapEquality();

  @override
  bool operator ==(Object other) =>
      other is ChatRights &&
      other.member == member &&
      other.writes == writes &&
      _mediaEquality.equals(other.media, media) &&
      other.stickers == stickers &&
      other.fileSize == fileSize &&
      other.editsEveryMessage == editsEveryMessage;

  @override
  int get hashCode => Object.hash(
    member,
    writes,
    _mediaEquality.hash(media),
    stickers,
    fileSize,
    editsEveryMessage,
  );

  @override
  String toString() =>
      'ChatRights(member: $member, writes: $writes, media: $media, '
      'stickers: $stickers, fileSize: $fileSize, '
      'editsEveryMessage: $editsEveryMessage)';
}
