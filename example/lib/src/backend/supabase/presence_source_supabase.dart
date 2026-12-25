import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy.dart';
import 'package:content_model/content_model.dart';

/// [PresenceSource] over the backend: the signed-in user's private
/// broadcast channel `user:<id>` for the live feed, and the presence RPCs
/// (`update_status`, `send_chat_action`, `get_statuses`,
/// `get_chat_online`, `set_last_seen_privacy`) as the signed-in user.
///
/// ## Wire
///
/// | Event / answer | Shape |
/// | --- | --- |
/// | `status` event, a `get_statuses` row | `{user_id, kind, until?, last_seen?}`: `kind` one of `online` (with `until`), `offline` (with `last_seen`), `recently`, `within_week`, `within_month`, `long_ago`; times in Unix milliseconds |
/// | `action` event | `{chat_id, user_id, name, kind}`; a null `kind` is a cancel |
/// | `update_status` | `{server_time}` in Unix milliseconds |
/// | `get_chat_online` | `{members, online}` |
///
/// A malformed event is dropped; a malformed answer fails its request as
/// the server refusing. A [BackendUnreachable] is [PresenceUnreachable].
final class BackendPresenceSource implements PresenceRemote {
  /// The presence of [session]'s user over [transport].
  BackendPresenceSource({
    required BackendTransport transport,
    required BackendSession session,
  }) : _transport = transport,
       _session = session;

  final BackendTransport _transport;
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
      stop = _transport.followBroadcast(
        topic: 'user:$user',
        onEvent: (event, payload) {
          if (stopped) return;
          if (signalOf(event, payload) case final signal?) onSignal(signal);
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
    final ids = users.toSet().toList();
    if (ids.isEmpty) return const {};
    final answer = await _call('get_statuses', {'p_user_ids': ids});
    return {
      for (final row in answer as List<Object?>)
        if (row case final Map<String, dynamic> row)
          if (statusOf(row) case (final user, final status)) user: status,
    };
  }

  @override
  Future<ChatOnline> chatOnline(CachedChatId chat) async {
    final answer = await _call('get_chat_online', {
      'p_chat_id': _serverIdOf(chat),
    });
    if (answer case {
      'members': final int members,
      'online': final int online,
    }) {
      return ChatOnline(members: members, online: online);
    }
    throw FormatException('get_chat_online answered $answer');
  }

  @override
  Future<DateTime> setOnline({required bool online}) async {
    final answer = await _call('update_status', {'p_offline': !online});
    if (answer case {'server_time': final int ms}) {
      return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    }
    throw FormatException('update_status answered $answer');
  }

  @override
  Future<void> sendAction(CachedChatId chat, SendActionKind? kind) => _call(
    'send_chat_action',
    {'p_chat_id': _serverIdOf(chat), 'p_kind': kind?.value},
  );

  static int _serverIdOf(CachedChatId chat) =>
      BackendChatDataSource.chatIdOfCache(chat) ??
      (throw ArgumentError.value(chat, 'chat', 'not a backend chat'));

  @override
  Future<void> setPrivacy(LastSeenPrivacy privacy) =>
      _call('set_last_seen_privacy', {'p_privacy': privacy.value});

  /// A row of the backend names its sender `user<id>`.
  @override
  UserId? userOf(CachedChatId chat, String sender) =>
      switch (sender.startsWith(_senderPrefix)) {
        true => switch (int.tryParse(sender.substring(_senderPrefix.length))) {
          final id? => UserId(id),
          null => null,
        },
        false => null,
      };

  static const String _senderPrefix = 'user';

  Future<Object?> _call(String function, Map<String, Object?> params) async {
    try {
      return await _transport.rpc(function, params);
    } on BackendUnreachable catch (error) {
      throw PresenceUnreachable(error);
    }
  }

  /// The signal an [event] with [payload] carries; null for one this build
  /// does not read.
  static PresenceSignal? signalOf(String event, Map<String, dynamic> payload) {
    switch (event) {
      case 'status':
        return switch (statusOf(payload)) {
          (final user, final status) => PresenceSignal.status(user, status),
          null => null,
        };
      case 'action':
        if (payload case {
          'chat_id': final int chat,
          'user_id': final int user,
        }) {
          final id = BackendChatDataSource.cacheIdOf(chat);
          return switch (payload['kind']) {
            null => PresenceSignal.cancel(id, UserId(user)),
            final String kind => PresenceSignal.action(
              SendAction(
                chat: id,
                user: UserId(user),
                name: switch (payload['name']) {
                  final String name => name,
                  _ => '',
                },
                kind: SendActionKind.fromValue(kind),
              ),
            ),
            _ => null,
          };
        }
        return null;
      default:
        return null;
    }
  }

  /// A status row: its user and status; null when malformed.
  static (UserId, UserStatus)? statusOf(Map<String, dynamic> row) {
    final user = switch (row['user_id']) {
      final int id => UserId(id),
      _ => null,
    };
    if (user == null) return null;
    DateTime? at(String key) => switch (row[key]) {
      final int ms => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      _ => null,
    };
    final status = switch (row['kind']) {
      'online' => switch (at('until')) {
        final until? => UserStatus.online(until),
        null => null,
      },
      'offline' => switch (at('last_seen')) {
        final seen? => UserStatus.offline(seen),
        null => null,
      },
      'recently' => const UserStatus.recently(),
      'within_week' => const UserStatus.withinWeek(),
      'within_month' => const UserStatus.withinMonth(),
      'long_ago' => const UserStatus.longAgo(),
      _ => null,
    };
    return switch (status) {
      final status? => (user, status),
      null => null,
    };
  }
}
