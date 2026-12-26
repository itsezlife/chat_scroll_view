/// The backend's presence source: the presence RPCs' arguments and
/// answers, and the user's private broadcast channel read as signals.
///
/// **Seam:** `PresenceSource$Supabase` over a transport that records each
/// call and plays broadcast events.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/presence_source_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/last_seen_privacy.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_transport_fake.dart';

Future<(PresenceSource$Supabase, BackendTransport$Fake)> _source([
  Map<String, Object?> answers = const {},
]) async {
  final transport = BackendTransport$Fake(
    rpc: (function, _) => switch (answers[function]) {
      final Exception failure => throw failure,
      final answer => answer,
    },
  );
  final store = FakeKeyValueStore();
  await store.write(
    'backend_session',
    'user_id',
    const StoredValue('7', version: 1),
  );
  return (
    PresenceSource$Supabase(
      client: transport.client,
      session: BackendSession(client: transport.client, store: store),
    ),
    transport,
  );
}

const _chat = CachedChatId('backend.42');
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
    play('status', {'kind': 'recently'});
    play('action', {'chat_id': '42', 'user_id': 3});
    play('other', const {});
    expect(signals, [
      const PresenceSignal.action(
        SendAction(
          chat: _chat,
          user: UserId(3),
          name: 'Anna',
          kind: SendActionKind.uploadingPhoto,
        ),
      ),
      const PresenceSignal.cancel(_chat, UserId(3)),
      PresenceSignal.status(const UserId(3), UserStatus.online(_at)),
      const PresenceSignal.status(UserId(4), UserStatus.withinWeek()),
    ]);
    stop();
    expect(transport.topics, isEmpty);
  });

  test('the requests and their answers', () async {
    final (source, transport) = await _source({
      'update_status': {'server_time': _at.millisecondsSinceEpoch},
      'get_statuses': [
        {
          'user_id': 3,
          'kind': 'offline',
          'last_seen': _at.millisecondsSinceEpoch,
        },
        {'user_id': 4, 'kind': 'recently'},
        {'user_id': 5, 'kind': 'a_later_kind'},
      ],
      'get_chat_online': {'members': 12, 'online': 3},
    });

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
    final (source, _) = await _source({
      'update_status': const BackendFailure.unreachable('offline'),
    });
    await expectLater(
      source.setOnline(online: true),
      throwsA(isA<PresenceUnreachable>()),
    );
  });

  test('nor is one whose answer something else gave', () async {
    final (source, _) = await _source({
      'update_status': const BackendFailure.malformed(
        'update_status',
        FormatException('a page'),
      ),
    });
    await expectLater(
      source.setOnline(online: true),
      throwsA(isA<PresenceUnreachable>()),
    );
  });
}
