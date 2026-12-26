/// The backend's DTOs as the domain: one row per update kind, a dialog, the
/// counters taken as sent, strict decoding, a chat's messages, presence and
/// the notification settings.
///
/// **Seam:** `BackendUpdateDto.fromJson` / `BackendDialogDto.fromJson` (the
/// generated decoding) and `BackendAdapter`, over JSON of the shapes
/// the SQL functions send.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_message_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_presence_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_settings_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_sync_dto.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../support/backend_payloads.dart';

const _me = 1;
const _chat = CachedChatId('backend.3');
final _at = DateTime.utc(2026, 12, 8, 10);
final _seconds = _at.millisecondsSinceEpoch ~/ 1000;

Map<String, dynamic> _row(String kind, Map<String, dynamic> payload) => {
  'user_id': _me,
  'pts': 7,
  'pts_count': 1,
  'kind': kind,
  'chat_id': 3,
  'message_id': 41,
  'payload': payload,
  'at': '2026-12-08T10:00:00.123456+00:00',
};

Map<String, dynamic> _message({String content = 'Hello\nthere'}) => {
  'id': 41,
  'chat_id': 3,
  'sender_id': 2,
  'created_at': _seconds,
  'updated_at': _seconds,
  'kind': 0,
  'flags': 0,
  'reply_to_id': null,
  'content': content,
  'rich_content': null,
  'extra': <String, dynamic>{},
  'client_message_id': 'c-41',
};

Map<String, dynamic> _reactionsJson() => {
  'counts': [
    {'reaction': 'unicode:1F44D', 'count': 2, 'chosen_order': 0},
    {'reaction': 'document:77', 'count': 1, 'chosen_order': null},
    {'reaction': 'star:1', 'count': 9, 'chosen_order': null},
  ],
  'recent': [
    {
      'user_id': 2,
      'reaction': 'document:77',
      'date': _seconds,
      'unread': true,
      'mine': false,
    },
    {
      'user_id': _me,
      'reaction': 'unicode:1F44D',
      'date': _seconds,
      'unread': false,
      'mine': true,
    },
  ],
  'can_see_list': true,
};

// [_reactionsJson], without the reaction of a form this build does not know.
final _reactions = MessageReactions(
  const [
    ReactionCount(Reaction.emoji('\u{1F44D}'), count: 2, chosenOrder: 0),
    ReactionCount(Reaction.custom(ContentKey.document('77')), count: 1),
  ],
  recent: [
    Reactor(
      user: const UserId(2),
      reaction: const Reaction.custom(ContentKey.document('77')),
      date: _at,
      unread: true,
    ),
    Reactor(
      user: const UserId(_me),
      reaction: const Reaction.emoji('\u{1F44D}'),
      date: _at,
      mine: true,
    ),
  ],
  canSeeList: true,
);

const Map<String, dynamic> _counters = {
  'unread_count': 4,
  'unread_mentions': 1,
  'read_inbox_max_id': 37,
  'read_outbox_max_id': 30,
};

Map<String, dynamic> _top({int sender = 2}) => {
  'id': 40,
  'sender_id': sender,
  'created_at': _seconds,
  'kind': 0,
  'flags': 0,
  'content_preview': 'Before',
};

Map<String, dynamic> _dialog() => {
  'chat_id': 3,
  'kind': 0,
  'parent_id': null,
  'title': 'Ada',
  'peer_id': 2,
  'avatar_url': 'https://example.invalid/a.png',
  'member_count': 2,
  'top_message': _top(sender: _me),
  'unread_count': 2,
  'unread_mentions': 1,
  'read_inbox_max_id': 38,
  'read_outbox_max_id': 40,
  'marked_unread': false,
  'pinned_rank': 0,
  'folder': 1,
  'muted_until': _seconds + 60,
  'draft': {'text': 'unsent', 'date': _seconds},
  'order_date': _seconds,
};

void main() {
  const adapter = BackendAdapter(
    userId: _me,
    now: _now,
    describe: BundledPacks.describe,
  );
  final message = adapter.messageOf(BackendMessageDto.fromJson(_message()));

  SyncUpdate updateOf(Map<String, dynamic> row) =>
      adapter.updateOf(BackendUpdateDto.fromJson(row));

  group('one update per kind', () {
    final cases = <String, (Map<String, dynamic>, SyncUpdate)>{
      'new_message': (
        _row('new_message', {
          'message': _message(),
          'outgoing': false,
          'mentions_me': true,
          'counters': _counters,
        }),
        SyncUpdate.newMessage(
          _chat,
          message,
          preview: MessagePreview.text('Hello there'),
          clientMessageId: 'c-41',
          mentionsMe: true,
          unreadCount: 4,
        ),
      ),
      'edit_message': (
        _row('edit_message', {'message': _message(), 'counters': _counters}),
        SyncUpdate.editMessage(
          _chat,
          message,
          preview: MessagePreview.text('Hello there'),
        ),
      ),
      'edit_message, with reactions': (
        _row('edit_message', {
          'message': _message(),
          'reactions': _reactionsJson(),
        }),
        SyncUpdate.editMessage(
          _chat,
          message.withReactions(_reactions),
          preview: MessagePreview.text('Hello there'),
        ),
      ),
      'message_reactions': (
        _row('message_reactions', {
          'reactions': _reactionsJson(),
          'counters': _counters,
        }),
        SyncUpdate.messageReactions(_chat, 41, _reactions),
      ),
      'message_reactions, the last one gone': (
        _row('message_reactions', {'reactions': null}),
        const SyncUpdate.messageReactions(_chat, 41, null),
      ),
      'delete_messages': (
        _row('delete_messages', {
          'ids': [41],
          'top_changed': true,
          'new_top': _top(),
          'counters': _counters,
        }),
        SyncUpdate.deleteMessages(
          _chat,
          const [41],
          topChanged: true,
          newTop: ChatTopMessage(
            id: 40,
            sender: 'user2',
            date: _at,
            preview: MessagePreview.text('Before'),
            outgoing: false,
          ),
          unreadCount: 4,
          unreadMentions: 1,
        ),
      ),
      'delete_messages, the chat left empty': (
        _row('delete_messages', {
          'ids': [41],
          'top_changed': true,
          'new_top': null,
        }),
        const SyncUpdate.deleteMessages(_chat, [41], topChanged: true),
      ),
      'read_inbox': (
        _row('read_inbox', {
          'max_id': 41,
          'still_unread_count': 0,
          'counters': _counters,
        }),
        const SyncUpdate.readInbox(_chat, maxId: 41, stillUnread: 0),
      ),
      'read_outbox': (
        _row('read_outbox', {'max_id': 39}),
        const SyncUpdate.readOutbox(_chat, maxId: 39),
      ),
      'chat_removed': (
        _row('chat_removed', {'counters': null}),
        const SyncUpdate.chatRemoved(_chat),
      ),
      'draft': (
        _row('draft', {
          'draft': {'text': 'later', 'date': _seconds},
        }),
        SyncUpdate.draft(
          _chat,
          ChatDraft(text: const RichText.plain('later'), date: _at),
        ),
      ),
      'draft cleared': (
        _row('draft', {'draft': null}),
        const SyncUpdate.draft(_chat, null),
      ),
      'pinned_order': (
        {
          ..._row('pinned_order', {
            'chat_ids': [3, 1],
          }),
          'chat_id': null,
        },
        const SyncUpdate.pinnedOrder([
          CachedChatId('backend.3'),
          CachedChatId('backend.1'),
        ]),
      ),
      'a kind this build does not know': (
        _row('future_kind', {'emoji': 'x'}),
        const SyncUpdate.unknown('future_kind'),
      ),
      'notify_settings': (
        {
          ..._row('notify_settings', {
            'settings': {
              'direct': {'muted_until': null, 'preview': true},
              'group': {'muted_until': null, 'preview': false},
              'channel': {'muted_until': null, 'preview': true},
            },
          }),
          'chat_id': null,
          'message_id': null,
        },
        const SyncUpdate.notifySettings(
          AccountNotifySettings(group: KindNotifySettings(preview: false)),
        ),
      ),
    };
    for (final MapEntry(key: name, value: (row, expected)) in cases.entries) {
      test(name, () => expect(updateOf(row), expected));
    }

    test('chat_summary', () {
      final update = updateOf(_row('chat_summary', {'dialog': _dialog()}));

      expect(
        update,
        SyncUpdate.chatSummary(
          adapter.summaryOf(BackendDialogDto.fromJson(_dialog())),
        ),
      );
    });
  });

  test('a row is a batch at its pts, dated by its time', () {
    final batch = adapter.batchOf(
      BackendUpdateDto.fromJson(_row('read_outbox', {'max_id': 39})),
    );

    expect(batch.pts, 7);
    expect(batch.ptsCount, 1);
    expect(batch.date, DateTime.utc(2026, 12, 8, 10, 0, 0, 123, 456));
  });

  test('a dialog as the chat list holds it', () {
    final summary = adapter.summaryOf(BackendDialogDto.fromJson(_dialog()));

    expect(summary.chat, _chat);
    expect(summary.title, 'Ada');
    expect(summary.kind, ChatKind.direct);
    expect(summary.peer, const UserId(2));
    expect(summary.topMessage?.outgoing, isTrue);
    expect(summary.topMessage?.preview, MessagePreview.text('Before'));
    expect(summary.unreadCount, 2);
    expect(summary.unreadMentions, 1);
    expect(summary.unreadReactions, 0);
    expect(summary.readInboxMaxId, 38);
    expect(summary.readOutboxMaxId, 40);
    expect(summary.pinnedRank, 0);
    expect(summary.folder, ChatFolder.archive);
    expect(summary.muted, isTrue);
    expect(summary.draft?.text.plain, 'unsent');
    expect(summary.avatarVersion, isNotNull);
    expect(
      adapter.summaryOf(BackendDialogDto.fromJson(_dialog())).avatarVersion,
      summary.avatarVersion,
    );
  });

  test('a dialog says how many messages have an unread reaction', () {
    final dialog = {..._dialog(), 'unread_reactions': 3};

    expect(
      adapter.summaryOf(BackendDialogDto.fromJson(dialog)).unreadReactions,
      3,
    );
  });

  test('a dialog says contact and bot; one from a server before them reads '
      'neither', () {
    final both = {..._dialog(), 'contact': true, 'bot': true};
    final summary = adapter.summaryOf(BackendDialogDto.fromJson(both));
    expect((summary.contact, summary.bot), (true, true));

    final before = adapter.summaryOf(BackendDialogDto.fromJson(_dialog()));
    expect((before.contact, before.bot), (false, false));
  });

  test('a filters update is the whole list, chats as the cache names them, '
      'a kind this build does not know passed over', () {
    final update = updateOf({
      ..._row('filters', {
        'filters': [
          {
            'id': 2,
            'title': 'Work',
            'include_kinds': ['groups', 'non_contacts', 'robots'],
            'exclude_muted': true,
            'exclude_read': false,
            'exclude_archived': true,
            'always': [3],
            'never': [4],
            'pinned': [5, 6],
          },
          {
            'id': 3,
            'title': 'Empty',
            'include_kinds': <String>[],
            'exclude_muted': false,
            'exclude_read': false,
            'exclude_archived': false,
            'always': <int>[],
            'never': <int>[],
            'pinned': <int>[],
          },
        ],
      }),
      'chat_id': null,
    });

    expect(
      update,
      SyncUpdate.filters(
        ChatFilters([
          ChatFilter(
            id: const ChatFilterId(2),
            title: 'Work',
            kinds: ChatFilterKinds.groups | ChatFilterKinds.nonContacts,
            excludeMuted: true,
            excludeArchived: true,
            always: const [CachedChatId('backend.3')],
            never: const [CachedChatId('backend.4')],
            pinned: const [
              CachedChatId('backend.5'),
              CachedChatId('backend.6'),
            ],
          ),
          ChatFilter(id: const ChatFilterId(3), title: 'Empty'),
        ]),
      ),
    );
  });

  test('only a direct chat names its peer', () {
    final group = {..._dialog(), 'kind': 1};

    expect(adapter.summaryOf(BackendDialogDto.fromJson(group)).peer, isNull);
  });

  test('a mute that ended is not muted', () {
    final dialog = {..._dialog(), 'muted_until': _seconds - 1};

    expect(adapter.summaryOf(BackendDialogDto.fromJson(dialog)).muted, isFalse);
  });

  test('differences: complete, slice, too long, empty', () {
    Difference of(Map<String, dynamic> json) =>
        adapter.differenceOf(BackendDifferenceDto.fromJson(json));
    final state = {'pts': 9, 'date': _seconds};
    final rows = [
      _row('read_outbox', {'max_id': 39}),
    ];

    expect(
      of({'updates': rows, 'state': state, 'slice': false, 'too_long': false}),
      isA<Difference$Complete>(),
    );
    expect(
      of({'updates': rows, 'state': state, 'slice': true, 'too_long': false}),
      isA<Difference$Slice>(),
    );
    expect(
      of({
        'updates': <Object?>[],
        'state': state,
        'slice': false,
        'too_long': true,
      }),
      Difference.tooLong(SyncState(pts: 9, date: _at)),
    );
    expect(
      of({
        'updates': <Object?>[],
        'state': state,
        'slice': false,
        'too_long': false,
      }),
      Difference.empty(SyncState(pts: 9, date: _at)),
    );
  });

  group('strict decoding', () {
    test('a missing field throws, it is not defaulted', () {
      final row = _row('read_inbox', {'max_id': 41});

      expect(
        () => BackendUpdateDto.fromJson(row),
        throwsA(isA<CheckedFromJsonException>()),
      );
    });

    test('a field of the wrong type throws', () {
      final row = {
        ..._row('read_outbox', {'max_id': 39}),
        'pts': 'seven',
      };

      expect(
        () => BackendUpdateDto.fromJson(row),
        throwsA(isA<CheckedFromJsonException>()),
      );
    });

    test('a chat update without a chat is refused', () {
      final row = {
        ..._row('read_outbox', {'max_id': 39}),
        'chat_id': null,
      };

      expect(() => updateOf(row), throwsFormatException);
    });

    test('a chat of a kind the app does not know is refused', () {
      final dialog = {..._dialog(), 'kind': 9};

      expect(
        () => adapter.summaryOf(BackendDialogDto.fromJson(dialog)),
        throwsFormatException,
      );
    });

    test('keys the server adds later are ignored', () {
      final row = {
        ..._row('read_outbox', {'max_id': 39, 'new_key': 1}),
        'x': 2,
      };

      expect(updateOf(row), const SyncUpdate.readOutbox(_chat, maxId: 39));
    });
  });

  group('messages', () {
    BackendMessageDto message(
      int id, {
      String content = 'hello',
      Map<String, dynamic>? extra,
    }) => BackendMessageDto.fromJson(
      BackendPayloads.message(id, content: content, extra: extra),
    );

    test("a row is named by its sender, or by the shipped history's", () {
      final row = BackendAdapter.rowOf(message(7));

      expect((row.id, row.sender, row.content), (7, 'user2', 'hello'));
      expect(row.senderId, const UserId(2));
      expect(row.createdAt, DateTime.utc(2020, 3, 2, 0, 19, 16));
      expect(row.updatedAt, DateTime.utc(2020, 3, 2, 0, 20, 16));
      final shipped = BackendAdapter.rowOf(
        message(7, extra: {'legacy_sender': 'alice'}),
      );
      expect((shipped.sender, shipped.senderId), ('alice', null));
    });

    test('a stored body with no link is detected as the row is made', () {
      expect(
        BackendAdapter.rowOf(message(7, content: 'https://a.com')).content,
        '[https://a.com](https://a.com)',
      );
    });

    test('a range leaves its tombstones out', () {
      final range = BackendMessagesDto.fromJson(
        BackendPayloads.messages([
          BackendPayloads.message(64),
          BackendPayloads.message(65, content: '', flags: 2),
          BackendPayloads.message(66, flags: 1),
        ]),
      );

      expect(
        [for (final row in BackendAdapter.rowsOf(range)) row.id],
        [64, 66],
      );
    });

    test('changes: a delete, an upsert as the cache keeps it, a tombstone '
        'as a delete', () {
      final changes = BackendAdapter.changesOf(
        BackendChangesDto.fromJson(BackendPayloads.changes()),
      );

      final since = changes as MessageChanges$Since;
      expect(since.cursor, '1583108356000000:5');
      final [deleted, upserted, tombstone] = since.changes;
      expect((deleted as MessageChange$Delete).id, 3);
      expect(
        (upserted as MessageChange$Upsert).message,
        adapter.messageOf(message(4, content: 'edited')),
      );
      expect((tombstone as MessageChange$Delete).id, 5);
    });

    test('changes too far to list keep the cursor to start from', () {
      final changes = BackendAdapter.changesOf(
        BackendChangesDto.fromJson(const {
          'changes': <Object?>[],
          'cursor': '9:9',
          'too_far': true,
        }),
      );

      expect(
        changes,
        isA<MessageChanges$TooFar>().having((c) => c.cursor, 'cursor', '9:9'),
      );
    });

    test('a change of a message without it is refused', () {
      expect(
        () => BackendAdapter.changesOf(
          BackendChangesDto.fromJson(const {
            'changes': [
              {'id': 4, 'deleted': false},
            ],
            'cursor': '9:9',
            'too_far': false,
          }),
        ),
        throwsFormatException,
      );
    });
  });

  group('presence', () {
    final ms = _at.millisecondsSinceEpoch;

    test('a status; none for a later kind or one without its time', () {
      final rows = <(Map<String, dynamic>, UserStatus?)>[
        ({'kind': 'online', 'until': ms}, UserStatus.online(_at)),
        ({'kind': 'offline', 'last_seen': ms}, UserStatus.offline(_at)),
        ({'kind': 'recently'}, const UserStatus.recently()),
        ({'kind': 'within_week'}, const UserStatus.withinWeek()),
        ({'kind': 'within_month'}, const UserStatus.withinMonth()),
        ({'kind': 'long_ago'}, const UserStatus.longAgo()),
        ({'kind': 'online'}, null),
        ({'kind': 'offline', 'until': ms}, null),
        ({'kind': 'asleep'}, null),
      ];
      for (final (json, status) in rows) {
        expect(
          BackendAdapter.statusOf(
            BackendStatusDto.fromJson({'user_id': 3, ...json}),
          ),
          status == null ? isNull : (const UserId(3), status),
          reason: '$json',
        );
      }
    });

    test('a send action, and its cancel', () {
      PresenceSignal of(String? kind) => BackendAdapter.actionOf(
        BackendChatActionDto(chatId: 3, userId: 2, name: 'Ada', kind: kind),
      );

      expect(
        of('typing'),
        const PresenceSignal.action(
          SendAction(
            chat: _chat,
            user: UserId(2),
            name: 'Ada',
            kind: SendActionKind.typing,
          ),
        ),
      );
      expect(of(null), const PresenceSignal.cancel(_chat, UserId(2)));
    });

    test("a chat online and the server's time", () {
      expect(
        BackendAdapter.onlineOf(
          const BackendChatOnlineDto(members: 12, online: 3),
        ),
        const ChatOnline(members: 12, online: 3),
      );
      expect(BackendAdapter.timeOf(BackendServerTimeDto(serverTime: ms)), _at);
    });
  });

  test('the notification settings', () {
    expect(
      BackendAdapter.notifySettingsOf(
        BackendNotifySettingsDto.fromJson(BackendPayloads.notifySettings()),
      ),
      AccountNotifySettings(
        group: KindNotifySettings(mute: ChatMute.until(DateTime.utc(2100))),
        channel: const KindNotifySettings(preview: false),
      ),
    );
  });
}

DateTime _now() => _at;
