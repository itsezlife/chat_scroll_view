/// The backend's presence source: the presence RPCs' arguments and
/// answers, and the user's private broadcast channel read as signals.
///
/// **Seam:** `BackendPresenceSource` over an in-memory `BackendTransport`
/// that records each call and plays broadcast events.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/features/chat/data/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_session.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:chat_scroll_view_example/src/features/presence/backend_presence_source.dart';
import 'package:chat_scroll_view_example/src/features/presence/last_seen_privacy.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Transport implements BackendTransport {
  final List<(String, Map<String, Object?>)> calls = [];
  final Map<String, Object? Function(Map<String, Object?> params)> answers = {};
  final Map<String, void Function(String, Map<String, dynamic>)> topics = {};
  bool unreachable = false;

  @override
  bool get signedIn => true;

  @override
  Future<void> signInAnonymously() async {}

  @override
  Future<Map<String, dynamic>> invoke(
    String function,
    Map<String, Object?> body,
  ) => fail('unexpected function $function');

  @override
  Future<Object?> rpc(String function, Map<String, Object?> params) async {
    calls.add((function, params));
    if (unreachable) throw const BackendUnreachable('offline');
    return answers[function]?.call(params);
  }

  @override
  Future<bool> probe() async => true;

  @override
  void Function() followInserts({
    required String table,
    required String column,
    required Object value,
    required void Function(Map<String, dynamic> row) onInsert,
    required void Function({required bool up}) onLink,
  }) => fail('unexpected follow of $table');

  @override
  void Function() followBroadcast({
    required String topic,
    required void Function(String event, Map<String, dynamic> payload) onEvent,
    required void Function({required bool up}) onLink,
  }) {
    topics[topic] = onEvent;
    scheduleMicrotask(() => onLink(up: true));
    return () => topics.remove(topic);
  }
}

Future<(BackendPresenceSource, _Transport)> _source() async {
  final transport = _Transport();
  final store = FakeKeyValueStore();
  await store.write(
    'backend_session',
    'user_id',
    const StoredValue('7', version: 1),
  );
  return (
    BackendPresenceSource(
      transport: transport,
      session: BackendSession(transport: transport, store: store),
    ),
    transport,
  );
}

final _chat = BackendChatDataSource.cacheIdOf(42);
final _at = DateTime.utc(2026, 12, 11, 12);

void main() {
  test('the feed is the user topic: actions, cancels and statuses', () async {
    final (source, transport) = await _source();
    final signals = <PresenceSignal>[];
    final links = <bool>[];
    final stop = source.listen(
      onSignal: signals.add,
      onLink: ({required up}) => links.add(up),
    );
    await pumpEventQueue();
    expect(transport.topics.keys, ['user:7']);
    expect(links, [true]);
    final play = transport.topics['user:7']!;
    play('action', {
      'chat_id': 42,
      'user_id': 3,
      'name': 'Anna',
      'kind': 'uploading_photo',
    });
    play('action', {'chat_id': 42, 'user_id': 3, 'name': 'Anna', 'kind': null});
    play('status', {
      'user_id': 3,
      'kind': 'online',
      'until': _at.millisecondsSinceEpoch,
    });
    play('status', {'user_id': 4, 'kind': 'within_week'});
    play('status', {'user_id': 5, 'kind': 'online'});
    play('other', const {});
    expect(signals, [
      PresenceSignal.action(
        SendAction(
          chat: _chat,
          user: const UserId(3),
          name: 'Anna',
          kind: SendActionKind.uploadingPhoto,
        ),
      ),
      PresenceSignal.cancel(_chat, const UserId(3)),
      PresenceSignal.status(const UserId(3), UserStatus.online(_at)),
      const PresenceSignal.status(UserId(4), UserStatus.withinWeek()),
    ]);
    stop();
    expect(transport.topics, isEmpty);
  });

  test('the requests and their answers', () async {
    final (source, transport) = await _source();
    final answers = transport.answers;
    answers['update_status'] = (_) => {
      'server_time': _at.millisecondsSinceEpoch,
    };
    answers['get_statuses'] = (_) => [
      {
        'user_id': 3,
        'kind': 'offline',
        'last_seen': _at.millisecondsSinceEpoch,
      },
      {'user_id': 4, 'kind': 'recently'},
    ];
    answers['get_chat_online'] = (_) => {'members': 12, 'online': 3};

    expect(await source.setOnline(online: true), _at);
    await source.setOnline(online: false);
    expect(await source.statuses([const UserId(3), const UserId(4)]), {
      const UserId(3): UserStatus.offline(_at),
      const UserId(4): const UserStatus.recently(),
    });
    expect(
      await source.chatOnline(_chat),
      const ChatOnline(members: 12, online: 3),
    );
    await source.sendAction(_chat, SendActionKind.typing);
    await source.sendAction(_chat, null);
    await source.setPrivacy(LastSeenPrivacy.nobody);
    expect(
      [for (final (name, params) in transport.calls) '$name $params'],
      [
        'update_status {p_offline: false}',
        'update_status {p_offline: true}',
        'get_statuses {p_user_ids: [3, 4]}',
        'get_chat_online {p_chat_id: 42}',
        'send_chat_action {p_chat_id: 42, p_kind: typing}',
        'send_chat_action {p_chat_id: 42, p_kind: null}',
        'set_last_seen_privacy {p_privacy: nobody}',
      ],
    );
  });

  test('a server not reached is presence unreachable', () async {
    final (source, transport) = await _source();
    transport.unreachable = true;
    await expectLater(
      source.setOnline(online: true),
      throwsA(isA<PresenceUnreachable>()),
    );
  });
}
