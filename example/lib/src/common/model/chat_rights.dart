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
    this.writes,
    this.media = const {},
    this.stickers,
    this.slowMode,
    this.fileSize,
    this.editsEveryMessage = false,
  });

  /// Whether the user posts in the chat at all; one who does not reads it.
  /// Null where the server does not say: the chat's kind does then.
  final bool? writes;

  /// The kinds of media the user may not send, each with why.
  final Map<MediaKind, DenialReason> media;

  /// Why the user may send no stickers; null where they may.
  final DenialReason? stickers;

  /// How long a member waits between two sends; null outside slow mode.
  final Duration? slowMode;

  /// The longest file the server takes, in bytes; null for any.
  final int? fileSize;

  /// Whether every message may be edited, whoever sent it and however old;
  /// else the user's own, for a time.
  final bool editsEveryMessage;

  /// What the user may do at [now] in a chat of [kind], messages held to
  /// [messageLength] code points.
  ///
  /// Where the server does not say whether the user writes, a channel is
  /// read and every other chat written in. A restriction until a date that
  /// has come denies nothing. Captions and albums keep the packages' limits.
  ChatCapabilities resolve(
    DateTime now, {
    required ChatDeliveryKind kind,
    required int messageLength,
  }) {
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
      other.writes == writes &&
      _mediaEquality.equals(other.media, media) &&
      other.stickers == stickers &&
      other.slowMode == slowMode &&
      other.fileSize == fileSize &&
      other.editsEveryMessage == editsEveryMessage;

  @override
  int get hashCode => Object.hash(
    writes,
    _mediaEquality.hash(media),
    stickers,
    slowMode,
    fileSize,
    editsEveryMessage,
  );

  @override
  String toString() =>
      'ChatRights(writes: $writes, media: $media, stickers: $stickers, '
      'slowMode: $slowMode, fileSize: $fileSize, '
      'editsEveryMessage: $editsEveryMessage)';
}
