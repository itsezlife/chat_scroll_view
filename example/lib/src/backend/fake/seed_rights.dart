import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:meta/meta.dart';

/// The terms an in-process server gives its rights on, the same in every
/// chat.
@immutable
final class SeedTerms {
  /// The demo's terms unless given.
  const SeedTerms({
    this.slowModeInterval = const Duration(seconds: 30),
    this.fileSizeLimit = 2000 * 1024 * 1024,
    this.unlock = 'boost',
  });

  /// How long a member waits between two sends in a chat in slow mode.
  final Duration slowModeInterval;

  /// The longest file the server takes, in bytes: 2000 MB unless given.
  final int fileSizeLimit;

  /// The opaque kind of what lifts a sticker ban: the chat's boosts.
  final String unlock;
}

/// What the user may do in a chat of the in-process server, resolved to a
/// [ChatCapabilities] value by [resolve].
///
/// A real host resolves its rights (creator, admin, a personal ban with its
/// date, the default ban, a boost) into outcomes; the demo names four
/// chats' worth of outcomes instead, so each denied form has a chat that
/// shows it. Which chat has which is the seed's (`SeedChat.rights`).
enum SeedRights {
  /// A member who may do everything, within the demo backend's limits.
  member,

  /// A channel the user reads but does not post in: the input row is the
  /// read-only bar.
  readOnly,

  /// A group whose admins banned some of what the user sends: photos and
  /// videos until a date, files and GIFs for everyone, voice for good, and
  /// stickers until the chat is boosted.
  banned,

  /// A group in slow mode: one send every 30 seconds.
  slowMode;

  /// The rights of a chat of [kind] that names none: a channel is read
  /// only, the others let a member do everything.
  static SeedRights forKind(ChatDeliveryKind kind) => switch (kind) {
    ChatDeliveryKind.channel => readOnly,
    ChatDeliveryKind.privateChat ||
    ChatDeliveryKind.savedMessages ||
    ChatDeliveryKind.group => member,
  };

  /// These chats let every message be edited, whoever sent it and however
  /// old, so that every edit can be tried on the messages they start with. A
  /// chat's default is the user's own messages, for a time.
  static const EditingCapabilities editing = EditingCapabilities.unrestricted;

  /// The capabilities of a chat with these rights, resolved at [now] (a
  /// dated ban ends a day after it) on the server's [terms]: messages of
  /// [messageLength] code points and files up to [SeedTerms.fileSizeLimit];
  /// captions and albums keep the defaults.
  ChatCapabilities resolve(
    DateTime now, {
    required int messageLength,
    SeedTerms terms = const SeedTerms(),
  }) {
    final limits = ChatLimits(
      messageLength: messageLength,
      fileSize: terms.fileSizeLimit,
    );
    return switch (this) {
      member => ChatCapabilities(limits: limits, editing: editing),
      readOnly => ChatCapabilities(
        writeAccess: const WriteAccess.readOnly(),
        limits: limits,
        editing: editing,
      ),
      banned => ChatCapabilities(
        sending: SendingCapabilities(
          media: SendableMedia(
            allowed: MediaKindSet.all.without(_bannedKinds),
            denials: {
              MediaKind.photo: DenialReason.restricted(
                until: now.add(const Duration(days: 1)),
              ),
              MediaKind.video: DenialReason.restricted(
                until: now.add(const Duration(days: 1)),
              ),
              MediaKind.file: const DenialReason.everyone(),
              MediaKind.animation: const DenialReason.everyone(),
              MediaKind.voice: const DenialReason.restricted(),
            },
          ),
          stickers: Capability.denied(DenialReason.unlockable(terms.unlock)),
        ),
        limits: limits,
        editing: editing,
      ),
      slowMode => ChatCapabilities(
        slowMode: SlowMode.active(interval: terms.slowModeInterval),
        limits: limits,
        editing: editing,
      ),
    };
  }

  static final MediaKindSet _bannedKinds = MediaKindSet.of({
    MediaKind.photo,
    MediaKind.video,
    MediaKind.file,
    MediaKind.animation,
    MediaKind.voice,
  });
}
