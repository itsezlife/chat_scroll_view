import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_message_cache_codec.dart';
import 'package:content_model/content_model.dart';

/// [PresenceSource] over the backend: the signed-in user's private
/// broadcast channel `user:<id>` for the live feed, and the presence RPCs
/// (`update_status`, `send_chat_action`, `get_statuses`,
/// `get_chat_online`, `set_last_seen_privacy`) as the signed-in user.
///
/// An event this build does not read is dropped; a malformed answer fails its
/// request as the server refusing. A [BackendFailure$Unreachable] is
/// [PresenceUnreachable].
final class PresenceSource$Supabase implements PresenceRemote {
  /// The presence of [session]'s user over [client].
  PresenceSource$Supabase({
    required BackendClient client,
    required BackendSession session,
  }) : _client = client,
       _session = session;

  final BackendClient _client;
  final BackendSession _session;

  @override
  void Function() listen({
    required void Function(PresenceSignal signal) onSignal,
    required void Function({required bool up}) onLink,
  }) {
    var stopped = false;
    void Function()? stop;
    // The topic is the user's: known once the session has joined.
    unawaited(() async {
      final int user;
      try {
        user = await _session.userId();
      } on Object {
        // No user yet (offline at the first launch): the feed reads down,
        // and the next start follows it.
        if (!stopped) onLink(up: false);
        return;
      }
      if (stopped) return;
      stop = _client.followPresence(
        userId: user,
        onStatus: (status) {
          if (stopped) return;
          if (BackendAdapter.statusOf(status) case (final user, final status)) {
            onSignal(PresenceSignal.status(user, status));
          }
        },
        onAction: (action) {
          if (!stopped) onSignal(BackendAdapter.actionOf(action));
        },
        onLink: ({required up}) {
          if (!stopped) onLink(up: up);
        },
      );
    }());
    return () {
      if (stopped) return;
      stopped = true;
      stop?.call();
    };
  }

  @override
  Future<Map<UserId, UserStatus>> statuses(Iterable<UserId> users) async {
    final ids = [for (final user in users.toSet()) user.value];
    if (ids.isEmpty) return const {};
    return {
      for (final dto in await _reached(_client.statuses(ids)))
        if (BackendAdapter.statusOf(dto) case (final user, final status))
          user: status,
    };
  }

  @override
  Future<ChatOnline> chatOnline(CachedChatId chat) async =>
      BackendAdapter.onlineOf(
        await _reached(
          _client.chatOnline(BackendRequestAdapter.chatIdOf(chat)),
        ),
      );

  @override
  Future<DateTime> setOnline({required bool online}) async =>
      BackendAdapter.timeOf(
        await _reached(_client.updateStatus(offline: !online)),
      );

  @override
  Future<void> sendAction(CachedChatId chat, SendActionKind? kind) => _reached(
    _client.sendChatAction(BackendRequestAdapter.chatIdOf(chat), kind?.value),
  );

  @override
  Future<void> setPrivacy(LastSeenPrivacy privacy) =>
      _reached(_client.setLastSeenPrivacy(privacy.value));

  @override
  UserId? userOf(CachedChatId chat, CachedMessage message) =>
      ChatMessageCacheCodec.senderIdOf(message);

  // [call], a server not reached told as the presence seam tells it.
  static Future<T> _reached<T>(Future<T> call) async {
    try {
      return await call;
    } on BackendFailure$Unreachable catch (error) {
      throw PresenceUnreachable(error);
    }
  }
}
