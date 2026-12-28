/// Every call of the one client goes under the connection link's eye, and
/// asks the range the backend can answer.
///
/// **Seam:** `BackendClient` over `BackendTransport$Observed`.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport_observed.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_settings_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_sync_dto.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_payloads.dart';
import '../../support/backend_transport_fake.dart';

void main() {
  final calls = <String, Future<Object?> Function(BackendClient client)>{
    'join_demo': (c) => c.join(),
    'get_state': (c) => c.state(),
    'get_difference': (c) => c.difference(1),
    'load_dialogs': (c) => c.dialogs(limit: 1),
    'get_peer_dialogs': (c) => c.peerDialogs([1]),
    'load_chat': (c) => c.loadChat(1),
    'load_messages': (c) => c.loadMessages(1, fromId: 1, toId: 2),
    'changes_since': (c) => c.changesSince(1, null),
    'send_message': (c) =>
        c.sendMessage(1, senderId: 1, content: 'x', clientMessageId: 'cm'),
    'edit_message': (c) =>
        c.editMessage(1, senderId: 1, content: 'x', editId: 'e', messageId: 1),
    'delete_message': (c) => c.deleteMessage(1, senderId: 1, messageId: 1),
    'get_read_state': (c) => c.readState(1, userId: 1),
    'read_history': (c) => c.readHistory(1, maxId: 1).then((_) => null),
    'update_chat_settings': (c) => c
        .updateChatSettings(1, const BackendChatSettingsDto.folder(folder: 0))
        .then((_) => null),
    'pin_chat': (c) => c.pinChat(1, pinned: true).then((_) => null),
    'reorder_pinned_chats': (c) =>
        c.reorderPinnedChats(0, [1]).then((_) => null),
    'delete_chat': (c) => c.deleteChat(1, how: 'leave').then((_) => null),
    'save_draft': (c) => c.saveDraft(1, 'x').then((_) => null),
    'add_contact': (c) => c.setContact(1, contact: true).then((_) => null),
    'remove_contact': (c) => c.setContact(1, contact: false).then((_) => null),
    'get_chat_filters': (c) => c.chatFilters(),
    'save_chat_filter': (c) => c
        .saveChatFilter(BackendChatFilterDto.fromJson(BackendPayloads.filter()))
        .then((_) => null),
    'delete_chat_filter': (c) => c.deleteChatFilter(1).then((_) => null),
    'reorder_chat_filters': (c) => c.reorderChatFilters([1]).then((_) => null),
    'pin_in_filter': (c) => c.pinInFilter(1, 1, pinned: true).then((_) => null),
    'reorder_filter_pinned': (c) =>
        c.reorderFilterPinned(1, [1]).then((_) => null),
    'get_statuses': (c) => c.statuses([1]),
    'get_chat_online': (c) => c.chatOnline(1),
    'update_status': (c) => c.updateStatus(offline: false),
    'send_chat_action': (c) => c.sendChatAction(1, null).then((_) => null),
    'set_last_seen_privacy': (c) =>
        c.setLastSeenPrivacy('nobody').then((_) => null),
    'get_notify_settings': (c) => c.notifySettings(),
    'set_notify_settings': (c) =>
        c.setNotifySettings(kind: 'group', mutedUntil: null, preview: true),
    'reset_notify_settings': (c) => c.resetNotifySettings(),
    'register_push_device': (c) => c
        .registerPushDevice(
          deviceId: 'd',
          platform: 'p',
          token: 't',
          keyId: 'i',
          key: 'k',
          locale: null,
          appVersion: null,
        )
        .then((_) => null),
    'unregister_push_device': (c) =>
        c.unregisterPushDevice('t').then((_) => null),
    'get_available_reactions': (c) => c.availableReactions(),
    'get_installed_packs': (c) => c.installedPacks(limit: 1),
    'get_pack': (c) => c.pack('p'),
    'get_pack_contents': (c) => c.packContents('p', limit: 1),
    'search_content': (c) => c.searchContent('q', limit: 1),
    'describe_content': (c) => c.describeContent(['document:1']),
    'get_content_file': (c) => c.contentFile('document:1'),
    'library/a.webp': (c) => c.downloadContent('a.webp'),
  };

  for (final MapEntry(key: function, value: call) in calls.entries) {
    test('the connection dropping during $function turns the link off, and '
        'the call fails unreachable', () async {
      final monitor = ConnectionMonitor();
      final link = TransportLink(
        monitor,
        reachable: true,
        probe: () async => false,
      );
      addTearDown(() {
        link.dispose();
        monitor.dispose();
      });
      Never drop(String _, Map<String, Object?> _) =>
          throw const BackendFailure.unreachable('dropped');
      final wire = BackendTransport$Fake(
        invoke: drop,
        rpc: drop,
        download: drop,
      );
      final client = BackendClient(BackendTransport$Observed(wire, link: link));

      await expectLater(
        call(client),
        throwsA(isA<BackendFailure$Unreachable>()),
      );

      expect(link.value, isFalse);
      expect([for (final (name, _) in wire.calls) name], [function]);
    });
  }

  test('a range is asked from the first id the backend can hold, a whole '
      'answer at most; an inverted one goes as it is', () async {
    final wire = BackendTransport$Fake(
      invoke: (_, _) => BackendPayloads.messages(const []),
    );
    final rows = <((int, int), (int, int, int))>[
      ((0, 63), (1, 63, 63)),
      ((-64, -1), (1, 1, 1)),
      ((64, 127), (64, 127, 64)),
      ((1, 1000), (1, 1000, 256)),
      ((10, 5), (10, 5, -4)),
    ];
    for (final ((from, to), asked) in rows) {
      await wire.client.loadMessages(1, fromId: from, toId: to);
      final (_, body) = wire.calls.last;
      expect((body['from_id'], body['to_id'], body['limit']), asked);
    }
  });

  test('an answer of the wrong shape is one failure, whatever its decoding '
      'threw', () async {
    final wire = BackendTransport$Fake(
      invoke: (_, _) => {'pts': 'seven'},
      rpc: (_, _) => 'words',
    );

    final throwsMalformed = throwsA(isA<BackendFailure$Malformed>());
    await expectLater(wire.client.state(), throwsMalformed);
    await expectLater(wire.client.chatFilters(), throwsMalformed);
    await expectLater(wire.client.notifySettings(), throwsMalformed);
    await expectLater(wire.client.pack('p'), throwsMalformed);
    await expectLater(wire.client.availableReactions(), throwsMalformed);
    await expectLater(
      BackendTransport$Fake(
        rpc: (_, _) => ['unicode:1F44D', 7],
      ).client.availableReactions(),
      throwsMalformed,
    );
  });

  test('a log row that does not decode is dropped, the next one heard', () {
    final wire = BackendTransport$Fake();
    final heard = <int>[];
    wire.client.followUpdates(
      userId: 1,
      onUpdate: (update) => heard.add(update.pts),
      onLink: ({required up}) {},
    );
    Map<String, dynamic> row(Object pts) => {
      'pts': pts,
      'pts_count': 1,
      'kind': 'read_outbox',
      'chat_id': 1,
      'message_id': null,
      'payload': {'max_id': 3},
      'at': '2026-12-08T10:00:00+00:00',
    };

    wire.onInsert!(row('one'));
    wire.onInsert!(row(2));

    expect(heard, [2]);
  });
}
