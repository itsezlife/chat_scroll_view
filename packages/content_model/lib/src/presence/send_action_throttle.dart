import 'dart:async';

import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/presence/presence_policy.dart';
import 'package:content_model/src/presence/presence_source.dart';
import 'package:content_model/src/presence/send_action.dart';

/// The device's own send actions: what the user does, told to a chat at
/// most once per window.
///
/// ## State × trigger (per chat and kind)
///
/// | State | Trigger | Effect |
/// | --- | --- | --- |
/// | idle | [userActed] | sent; the kind's window ([PresencePolicy.intervalOf]) starts |
/// | window running | [userActed] | nothing |
/// | window passed | [userActed] | sent; the window starts again |
/// | a cancelling kind ([SendActionKind.cancels]) sent within its life | [userStopped] | a cancel sent; its window ends |
/// | any other | [userStopped] | nothing: typing and uploads end by the receiver's expiry |
/// | any | [messageSent] | every window of the chat ends; [userStopped] |
/// | any | [stopAll] (the app hid) | [userStopped] in every chat; every window ends |
/// | any | the host's `canSend` false (a chat the user cannot write to, editing) | nothing |
///
/// A send that fails is not retried: the next one supersedes it.
final class SendActionThrottle {
  /// Sends through [send] (a null kind is a cancel), in the chats [canSend]
  /// allows (every chat when null).
  SendActionThrottle({
    required Future<void> Function(CachedChatId chat, SendActionKind? kind)
    send,
    this.policy = PresencePolicy.standard,
    DateTime Function()? now,
    bool Function(CachedChatId chat)? canSend,
    void Function(Object error, StackTrace stackTrace)? onFailure,
  }) : _send = send,
       _now = now ?? DateTime.now,
       _canSend = canSend,
       _onFailure = onFailure;

  /// The windows.
  final PresencePolicy policy;

  final Future<void> Function(CachedChatId chat, SendActionKind? kind) _send;
  final DateTime Function() _now;
  final bool Function(CachedChatId chat)? _canSend;
  final void Function(Object error, StackTrace stackTrace)? _onFailure;

  /// When each kind was last sent to each chat.
  final Map<CachedChatId, Map<SendActionKind, DateTime>> _$sentAt = {};

  /// The last cancelling kind sent to each chat, and when.
  final Map<CachedChatId, ({SendActionKind kind, DateTime at})> _$cancellable =
      {};

  /// The user does [kind] in [chat] now (a key typed, an upload's progress,
  /// the sticker panel scrolled).
  void userActed(CachedChatId chat, SendActionKind kind) {
    if (_canSend?.call(chat) == false) return;
    final now = _now();
    final windows = _$sentAt.putIfAbsent(chat, () => {});
    if (windows[kind] case final last?
        when now.difference(last) < policy.intervalOf(kind)) {
      return;
    }
    windows[kind] = now;
    if (kind.cancels) _$cancellable[chat] = (kind: kind, at: now);
    _deliver(chat, kind);
  }

  /// The user stopped acting in [chat] (the sticker panel closed, a
  /// recording ended, the user left the chat).
  void userStopped(CachedChatId chat) {
    final last = _$cancellable.remove(chat);
    if (last == null) return;
    _$sentAt[chat]?.remove(last.kind);
    if (_now().difference(last.at) >= policy.lifeOf(last.kind)) return;
    if (_canSend?.call(chat) == false) return;
    _deliver(chat, null);
  }

  /// The user sent a message to [chat]: the next action there goes at once.
  void messageSent(CachedChatId chat) {
    userStopped(chat);
    _$sentAt.remove(chat);
  }

  /// The app hid: every chat stops.
  void stopAll() {
    _$cancellable.keys.toList().forEach(userStopped);
    _$sentAt.clear();
  }

  void _deliver(CachedChatId chat, SendActionKind? kind) {
    unawaited(
      Future.sync(() => _send(chat, kind)).then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          if (error is! PresenceUnreachable) {
            _onFailure?.call(error, stackTrace);
          }
        },
      ),
    );
  }
}
