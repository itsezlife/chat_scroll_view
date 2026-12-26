import 'dart:async';
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_project.dart';

import 'backend_library_fake.dart';

/// An in-memory demo backend behind [BackendTransport]: users, chats and
/// their members, each user's update log, the account sync functions and
/// RPCs, the content [library], and Realtime inserts of the log. Its answers have the shapes the
/// SQL functions send (`example/supabase/README.md`, "Account sync"), so a
/// test runs the real decoding over it, with no network.
///
/// Seeded with the demo users 1 and 2 and three chats: 1 (a group of both),
/// 2 (a group of both) and 3 (direct, 1 and 2). [reachable] off makes every
/// call throw [BackendFailure$Unreachable]; [refuse] makes the next calls of a
/// function throw [BackendFailure$Refused]; [answers] replaces a function's answer.
final class BackendServer$Fake implements BackendTransport {
  /// The seeded server, the clock at [now].
  BackendServer$Fake({DateTime? now})
    : _now = now ?? DateTime.utc(2026, 12, 8, 10);

  /// The server as a Supabase project the app opens.
  SupabaseProject get project =>
      SupabaseProject(url: 'http://fake.backend', transport: this);

  /// The app's client over the server.
  late final BackendClient client = BackendClient(this);

  DateTime _now;

  /// Whether calls reach the server.
  bool reachable = true;

  /// Whether the next message sent is stored and its answer lost.
  bool loseNextAnswer = false;

  /// Refusals by function name, thrown instead of answering.
  final Map<String, String> refuse = {};

  /// Answers by function name, sent instead of the server's own.
  final Map<String, Map<String, dynamic>> answers = {};

  /// Answers of the library's functions that are not theirs, by name.
  final Map<String, Object?> malformed = {};

  /// Every call, function or RPC name first.
  final List<(String, Map<String, Object?>)> calls = [];

  /// How many anonymous sign-ins happened.
  int signIns = 0;

  /// The demo user this device is signed in as, once joined.
  int? me;

  /// The demo users bound to an Auth user (another device's included).
  final Set<int> taken = {};

  bool _signedIn = false;
  int _nextGuest = 1000;

  final Map<int, _Chat> _chats = {
    1: _Chat(1, kind: 1, title: 'Demo', members: {1, 2}),
    2: _Chat(2, kind: 1, title: 'Second', members: {1, 2}),
    3: _Chat(3, kind: 0, members: {1, 2}),
  };
  final Map<int, List<Map<String, dynamic>>> _logs = {};

  /// Each user's chat filters, in order, as `get_chat_filters` answers.
  final Map<int, List<Map<String, dynamic>>> filters = {};

  /// Who reacted, by chat and message, the newest first, as
  /// `get_message_reactors` lists them to the signed-in user.
  final Map<(int, int), List<Map<String, dynamic>>> reactors = {};

  /// The signed-in user's oldest message with an unread reaction, by chat.
  final Map<int, int> oldestUnreadReaction = {};

  /// What `get_reaction_rules` answers, by chat; everything without one.
  final Map<int, Map<String, dynamic>> reactionRules = {};

  /// The packs, their files and the reactions there are.
  final BackendLibrary$Fake library = BackendLibrary$Fake();

  // Each user's pinned chats in order, and their contacts.
  final Map<int, List<int>> _pins = {};
  final Map<int, Set<int>> _contacts = {};
  final Map<int, int> _purged = {};
  final List<_Follower> _followers = [];

  /// Moves the clock by [by].
  void advance(Duration by) => _now = _now.add(by);

  int _seconds(DateTime at) => at.millisecondsSinceEpoch ~/ 1000;

  int _ptsOf(int user) => _logs[user]?.length ?? 0;

  // --- Changes the server makes ------------------------------------------

  /// [from] sends [content] to [chat]: a `new_message` for every member.
  /// Answers the message's id.
  int send(int chat, {int from = 2, String content = 'Hi', String? client}) {
    final room = _chats[chat]!;
    final id = ++room.lastId;
    final message = {
      'id': id,
      'chat_id': chat,
      'sender_id': from,
      'created_at': _seconds(_now),
      'updated_at': _seconds(_now),
      'kind': 0,
      'flags': 0,
      'reply_to_id': null,
      'content': content,
      'rich_content': null,
      'extra': <String, dynamic>{},
      'client_message_id': client,
    };
    room.top = {
      'id': id,
      'sender_id': from,
      'created_at': _seconds(_now),
      'kind': 0,
      'flags': 0,
      'content_preview': content,
    };
    room.messages[id] = message;
    for (final member in room.members) {
      if (member != from && id > room.readOf(member)) {
        room.unread[member] = room.unreadOf(member) + 1;
      }
      _append(member, 'new_message', chat, id, {
        'message': message,
        'outgoing': member == from,
        'mentions_me': false,
      });
    }
    return id;
  }

  /// [user] opens [ids] of [chat], as `open_content`: their devices are told
  /// of those new to them, each sender of theirs nobody opened before.
  List<int> open(int chat, List<int> ids, {required int user}) {
    final room = _chats[chat]!;
    final fresh = <int>[];
    final toldTo = <int, List<int>>{};
    for (final id in {...ids}.toList()..sort()) {
      final sender = room.messages[id]?['sender_id'] as int?;
      if (sender == null || sender == user) continue;
      final opens = room.opens.putIfAbsent(id, () => {});
      if (opens.isEmpty) (toldTo[sender] ??= []).add(id);
      if (opens.add(user)) fresh.add(id);
    }
    if (fresh.isNotEmpty) toldTo[user] = fresh;
    for (final MapEntry(key: told, value: ids) in toldTo.entries) {
      if (room.members.contains(told)) {
        _append(told, 'content_opened', chat, null, {'ids': ids});
      }
    }
    return fresh;
  }

  /// [content] in place of the text of [chat]'s message [id], for every
  /// member.
  void edit(int chat, int id, {required String content}) {
    final room = _chats[chat]!;
    final edited = room.messages[id] = {
      ...room.messages[id]!,
      'content': content,
      'updated_at': _seconds(_now),
    };
    for (final member in room.members) {
      _append(member, 'edit_message', chat, id, {
        'message': edited,
        'reactions': null,
        'content_opened': room.isOpened(id, member),
      });
    }
  }

  /// [chat]'s message [id] is gone, for every member.
  void delete(int chat, int id) {
    final room = _chats[chat]!
      ..messages.remove(id)
      ..opens.remove(id);
    for (final member in room.members) {
      _append(member, 'delete_messages', chat, null, {
        'ids': [id],
        'top_changed': false,
        'new_top': null,
      });
    }
  }

  /// Appends an update of a [kind] no client knows to [user]'s log.
  void appendUnknown(int user, {String kind = 'future_kind'}) =>
      _append(user, kind, 1, null, {'whatever': 1});

  /// Drops [user]'s log up to now: a difference from before is too long.
  void purge(int user) => _purged[user] = _ptsOf(user);

  void _append(
    int user,
    String kind,
    int? chat,
    int? messageId,
    Map<String, dynamic> payload,
  ) {
    final log = _logs.putIfAbsent(user, () => []);
    final room = chat == null ? null : _chats[chat];
    final row = <String, dynamic>{
      'pts': log.length + 1,
      'pts_count': 1,
      'kind': kind,
      'chat_id': chat,
      'message_id': messageId,
      'payload': {
        ...payload,
        if (room != null && room.members.contains(user))
          'counters': {
            'unread_count': room.unreadOf(user),
            'unread_mentions': 0,
            'read_inbox_max_id': room.readOf(user),
            'read_outbox_max_id': 0,
          },
      },
      'at': _now.toIso8601String(),
    };
    log.add(row);
    for (final follower in List.of(_followers)) {
      if (follower.user == user && follower.up) {
        follower.onInsert({...row, 'user_id': user});
      }
    }
  }

  /// Delivers [row] to [user]'s live feed as it is, logging nothing: a row
  /// of a shape the client cannot read.
  void deliverRaw(int user, Map<String, dynamic> row) {
    for (final follower in List.of(_followers)) {
      if (follower.user == user && follower.up) follower.onInsert(row);
    }
  }

  /// The live feed of every follower drops (the client resubscribes when
  /// [restoreFeed] is called); what is appended meanwhile is not delivered.
  void dropFeed() {
    for (final follower in _followers) {
      follower
        ..up = false
        ..onLink(up: false);
    }
  }

  /// The live feed is back: each follower is subscribed again.
  void restoreFeed() {
    for (final follower in _followers) {
      follower
        ..up = true
        ..onLink(up: true);
    }
  }

  /// How many feeds follow a log now.
  int get followers => _followers.length;

  // --- BackendTransport -----------------------------------------------------

  void _check(String name, Map<String, Object?> body) {
    calls.add((name, body));
    if (!reachable) throw BackendFailure$Unreachable('$name: offline');
    if (refuse[name] case final slug?) throw BackendFailure$Refused(slug);
  }

  int _caller() => switch (me) {
    final me? when _signedIn => me,
    _ => throw const BackendFailure$Refused('unauthorized'),
  };

  /// How many probes were asked.
  int probes = 0;

  @override
  Future<bool> probe() async {
    probes++;
    return reachable;
  }

  @override
  bool get signedIn => _signedIn;

  @override
  Future<void> signInAnonymously() async {
    _check('sign_in', const {});
    signIns++;
    _signedIn = true;
    me = null;
  }

  @override
  Future<Object?> rpc(String function, Map<String, Object?> params) async {
    _check(function, params);
    if (BackendLibrary$Fake.functions.contains(function)) {
      _caller();
      if (malformed.containsKey(function)) return malformed[function];
      return _late(() => library.answer(function, params));
    }
    switch (function) {
      case 'join_demo':
        if (!_signedIn) throw const BackendFailure$Refused('unauthorized');
        if (me == null) {
          final asUser = params['p_as_user'] as int?;
          if (asUser != null) {
            if (taken.contains(asUser)) {
              throw const BackendFailure$Refused('user_taken');
            }
            me = asUser;
          } else {
            me = _nextGuest++;
            for (final room in _chats.values) {
              if (room.kind == 1) room.members.add(me!);
            }
          }
          taken.add(me!);
        }
        return {
          'user_id': me,
          'state': {'pts': _ptsOf(me!), 'date': _seconds(_now)},
        };
      case 'read_history':
        final user = _caller();
        final room = _chats[params['p_chat_id']! as int]!;
        final mark = params['p_max_id']! as int;
        if (mark > room.readOf(user)) {
          room
            ..read[user] = mark
            ..unread[user] = 0;
          _append(user, 'read_inbox', room.id, mark, {
            'max_id': mark,
            'still_unread_count': 0,
          });
        }
        return {
          'unread_count': room.unreadOf(user),
          'unread_mentions': 0,
          'read_inbox_max_id': room.readOf(user),
          'read_outbox_max_id': 0,
        };
      case 'open_content':
        final user = _caller();
        return {
          'ids': open(
            params['p_chat_id']! as int,
            (params['p_message_ids']! as List).cast<int>(),
            user: user,
          ),
        };
      case 'set_message_reactions':
        _caller();
        return {'reactions': null};
      case 'read_reactions' || 'read_all_reactions':
        _caller();
        return {'unread_reactions': 0};
      case 'get_message_reactors':
        _caller();
        final only = params['p_reaction'] as String?;
        final listed = [
          for (final reactor
              in reactors[(
                    params['p_chat_id']! as int,
                    params['p_message_id']! as int,
                  )] ??
                  const <Map<String, dynamic>>[])
            if (only == null || reactor['reaction'] == only) reactor,
        ];
        final from = switch (params['p_cursor']) {
          final String cursor => int.parse(cursor),
          _ => 0,
        };
        final page = listed.skip(from).take(params['p_limit']! as int).toList();
        final next = from + page.length;
        return <String, dynamic>{
          'reactors': page,
          'total': listed.length,
          'next_cursor': next < listed.length ? '$next' : null,
        };
      case 'get_oldest_unread_reaction':
        _caller();
        return oldestUnreadReaction[params['p_chat_id']! as int];
      case 'get_reaction_rules':
        _caller();
        return reactionRules[params['p_chat_id']! as int] ??
            <String, dynamic>{
              'mode': 'all',
              'list': const <Object?>[],
              'own_limit': 1,
              'distinct_limit': 11,
              'custom': true,
              'can_react': true,
            };
      case 'get_chat_filters':
        return [...?filters[_caller()]];
      case 'save_chat_filter' ||
          'delete_chat_filter' ||
          'reorder_chat_filters' ||
          'pin_in_filter' ||
          'reorder_filter_pinned':
        // The filters as the call leaves them: a save replaces or adds
        // one, a delete drops one; the other calls keep them as they are
        // here, and every call logs them whole.
        final user = _caller();
        final list = filters.putIfAbsent(user, () => []);
        switch (function) {
          case 'save_chat_filter':
            final filter = (params['p_filter']! as Map).cast<String, dynamic>();
            final at = list.indexWhere((f) => f['id'] == filter['id']);
            if (at < 0) {
              list.add(filter);
            } else {
              list[at] = filter;
            }
          case 'delete_chat_filter':
            list.removeWhere((f) => f['id'] == params['p_id']);
        }
        _append(user, 'filters', null, null, {
          'filters': [...list],
        });
        return [...list];
      case 'update_chat_settings':
        final user = _caller();
        final chat = params['p_chat_id']! as int;
        _of(chat, user).settings.addAll(
          (params['p_settings']! as Map).cast<String, Object?>(),
        );
        _logDialog(user, chat);
        return null;
      case 'pin_chat':
        final user = _caller();
        final pins = _pins.putIfAbsent(user, () => []);
        final chat = params['p_chat_id']! as int;
        pins.remove(chat);
        if (params['p_pinned']! as bool) pins.insert(0, chat);
        _append(user, 'pinned_order', null, null, {
          'chat_ids': [...pins],
        });
        return null;
      case 'reorder_pinned_chats':
        final user = _caller();
        final order = (params['p_chat_ids']! as List).cast<int>();
        _pins[user] = [
          ...order,
          for (final chat in _pins[user] ?? const <int>[])
            if (!order.contains(chat)) chat,
        ];
        _append(user, 'pinned_order', null, null, {
          'chat_ids': [..._pins[user]!],
        });
        return null;
      case 'delete_chat':
        final user = _caller();
        final chat = params['p_chat_id']! as int;
        _chats[chat]!.members.remove(user);
        _append(user, 'chat_removed', chat, null, const {});
        return null;
      case 'add_contact' || 'remove_contact':
        final user = _caller();
        final contacts = _contacts.putIfAbsent(user, () => {});
        final other = params['p_user_id']! as int;
        final changed = function == 'add_contact'
            ? contacts.add(other)
            : contacts.remove(other);
        for (final room in _chats.values) {
          if (changed && room.kind == 0 && room.members.contains(other)) {
            _logDialog(user, room.id);
          }
        }
        return changed;
      case 'save_draft':
        final user = _caller();
        final chat = params['p_chat_id']! as int;
        final draft = switch (params['p_draft']) {
          final Map<Object?, Object?> draft => {
            ...draft.cast<String, Object?>(),
            'date': _seconds(_now),
          },
          _ => null,
        };
        _of(chat, user).draft = draft;
        _append(user, 'draft', chat, null, {'draft': draft});
        return draft;
    }
    if (answers[function] case final answer?) return answer;
    throw BackendFailure$Refused('not_found', function);
  }

  @override
  Future<Uint8List> download(
    String bucket,
    String path, {
    int start = 0,
    int? end,
  }) async {
    _check('download', {'path': path, 'start': start, 'end': end});
    _caller();
    return _late(() => library.download(path, start, end));
  }

  // What the library answers, after its latency; lost when the network went
  // meanwhile.
  Future<T> _late<T>(Future<T> Function() answer) async {
    if (library.latency > Duration.zero) {
      await Future<void>.delayed(library.latency);
      if (!reachable) throw const BackendFailure$Unreachable('cut off');
    }
    return await answer();
  }

  // What [user] keeps of [chat]: a chat they are not in is refused.
  _Member _of(int chat, int user) => switch (_chats[chat]) {
    final room? when room.members.contains(user) => room.own.putIfAbsent(
      user,
      _Member.new,
    ),
    _ => throw const BackendFailure$Refused('forbidden'),
  };

  void _logDialog(int user, int chat) {
    for (final dialog in _dialogsOf(user)) {
      if (dialog['chat_id'] == chat) {
        _append(user, 'chat_summary', chat, null, {'dialog': dialog});
      }
    }
  }

  @override
  Future<Map<String, dynamic>> invoke(
    String function,
    Map<String, Object?> body,
  ) async {
    _check(function, body);
    if (answers[function] case final answer?) return answer;
    final user = _caller();
    final state = {'pts': _ptsOf(user), 'date': _seconds(_now)};
    switch (function) {
      case 'send_message':
        final chat = body['chat_id']! as int;
        final client = body['client_message_id'] as String?;
        final room = _chats[chat]!;
        // Once per client message id.
        if (client == null ||
            room.named({'client_message_id': client}) == null) {
          send(
            chat,
            from: user,
            content: (body['content']! as String).trim(),
            client: client,
          );
        }
        if (loseNextAnswer) {
          loseNextAnswer = false;
          throw const BackendFailure$Unreachable('timed out');
        }
        return {
          'message': room.named({'client_message_id': client}),
        };
      case 'edit_message':
        final room = _chats[body['chat_id']! as int]!;
        final message = room.named(body);
        if (message == null) {
          throw const BackendFailure$Refused('message_not_found');
        }
        final id = message['id']! as int;
        final edit = body['edit_id']! as String;
        // The last edit of a message is not applied again.
        if (room.edits[id] == edit) return {'message': message};
        room.edits[id] = edit;
        this.edit(room.id, id, content: body['content']! as String);
        return {'message': room.messages[id]};
      case 'delete_message':
        final room = _chats[body['chat_id']! as int]!;
        // One deleted before, or never stored, is deleted too.
        if (room.named(body)?['id'] case final int id) {
          delete(room.id, id);
        }
        return {'deleted': true};
      case 'load_messages':
        final room = _chats[body['chat_id']! as int]!;
        final ids = room.messages.keys.toList()..sort();
        final from = body['from_id']! as int;
        final to = body['to_id']! as int;
        return {
          'messages': [
            for (final id in ids)
              if (id >= from && id <= to)
                {
                  ...room.messages[id]!,
                  'reactions': null,
                  'content_opened': room.isOpened(id, user),
                },
          ],
          'has_more': false,
          'has_older': ids.isNotEmpty && from > ids.first,
          'has_newer': ids.isNotEmpty && to < ids.last,
          'oldest_id': ids.firstOrNull,
          'newest_id': ids.lastOrNull,
          'requested_from': from,
          'requested_to': to,
        };
      case 'get_state':
        return {'user_id': user, ...state};
      case 'get_difference':
        final pts = body['pts']! as int;
        final limit = body['limit'] as int? ?? 200;
        final total = body['total_limit'] as int?;
        final present = _ptsOf(user);
        if (pts > present ||
            pts < (_purged[user] ?? 0) ||
            (total != null && present - pts > total)) {
          return {
            'updates': <Object?>[],
            'state': state,
            'slice': false,
            'too_long': true,
          };
        }
        final rows = _logs[user]?.skip(pts).take(limit).toList() ?? const [];
        final slice = pts + rows.length < present;
        return {
          'updates': rows,
          'state': slice
              ? {'pts': pts + rows.length, 'date': _seconds(_now)}
              : state,
          'slice': slice,
          'too_long': false,
        };
      case 'load_dialogs':
        final limit = body['limit'] as int? ?? 100;
        final offset = switch (body['page_token']) {
          final String token => int.parse(token),
          _ => 0,
        };
        final all = _dialogsOf(user);
        final page = all.skip(offset).take(limit).toList();
        return {
          'dialogs': page,
          'next_page_token': offset + page.length < all.length
              ? '${offset + page.length}'
              : null,
          'state': state,
        };
      case 'get_peer_dialogs':
        final ids = (body['chat_ids']! as List<Object?>).cast<int>().toSet();
        return {
          'dialogs': [
            for (final dialog in _dialogsOf(user))
              if (ids.contains(dialog['chat_id'])) dialog,
          ],
          'state': state,
        };
    }
    throw BackendFailure$Refused('not_found', function);
  }

  List<Map<String, dynamic>> _dialogsOf(int user) {
    int dateOf(_Chat room) => room.top?['created_at'] as int? ?? 0;
    final rooms =
        [
          for (final room in _chats.values)
            if (room.members.contains(user)) room,
        ]..sort((a, b) {
          final byDate = dateOf(b).compareTo(dateOf(a));
          return byDate != 0 ? byDate : b.id.compareTo(a.id);
        });
    return [
      for (final room in rooms)
        {
          'chat_id': room.id,
          'kind': room.kind,
          'parent_id': null,
          'title':
              room.title ?? 'User ${room.members.firstWhere((m) => m != user)}',
          'peer_id': room.kind == 0
              ? room.members.firstWhere((m) => m != user)
              : null,
          'avatar_url': null,
          'member_count': room.members.length,
          'top_message': room.top,
          'unread_count': room.unreadOf(user),
          'unread_mentions': 0,
          'read_inbox_max_id': room.readOf(user),
          'read_outbox_max_id': 0,
          'marked_unread': room.own[user]?.settings['marked_unread'] ?? false,
          'pinned_rank': switch (_pins[user]?.indexOf(room.id)) {
            final rank? when rank >= 0 => rank,
            _ => null,
          },
          'folder': room.own[user]?.settings['folder'] ?? 0,
          'muted_until': room.own[user]?.settings['muted_until'],
          'draft': room.own[user]?.draft,
          'contact':
              room.kind == 0 &&
              room.members.any(
                (m) => m != user && (_contacts[user]?.contains(m) ?? false),
              ),
          'order_date': room.top?['created_at'] ?? 0,
        },
    ];
  }

  @override
  void Function() followInserts({
    required String table,
    required String column,
    required Object value,
    required void Function(Map<String, dynamic> row) onInsert,
    required void Function({required bool up}) onLink,
  }) {
    assert(
      table == 'user_updates' && column == 'user_id',
      'Only the user log is followed: $table.$column',
    );
    final follower = _Follower(value as int, onInsert, onLink);
    _followers.add(follower);
    scheduleMicrotask(() {
      if (!_followers.contains(follower)) return;
      follower.up = true;
      onLink(up: true);
    });
    var stopped = false;
    return () {
      if (stopped) return;
      stopped = true;
      _followers.remove(follower);
    };
  }

  /// The broadcast listeners, by topic.
  final Map<
    String,
    List<void Function(String event, Map<String, dynamic> payload)>
  >
  broadcasts = {};

  /// Sends [event] with [payload] to every listener of [topic].
  void broadcast(String topic, String event, Map<String, dynamic> payload) {
    for (final listener in List.of(broadcasts[topic] ?? const [])) {
      listener(event, payload);
    }
  }

  @override
  void Function() followBroadcast({
    required String topic,
    required void Function(String event, Map<String, dynamic> payload) onEvent,
    required void Function({required bool up}) onLink,
  }) {
    final listeners = broadcasts.putIfAbsent(topic, () => []);
    listeners.add(onEvent);
    var stopped = false;
    scheduleMicrotask(() {
      if (!stopped) onLink(up: true);
    });
    return () {
      if (stopped) return;
      stopped = true;
      listeners.remove(onEvent);
    };
  }
}

final class _Chat {
  _Chat(this.id, {required this.kind, required this.members, this.title});

  final int id;
  final int kind;
  final String? title;
  final Set<int> members;
  final Map<int, int> read = {};
  final Map<int, int> unread = {};

  /// What each member keeps of the chat.
  final Map<int, _Member> own = {};
  int lastId = 0;
  Map<String, dynamic>? top;

  /// The messages stored and not deleted, by id.
  final Map<int, Map<String, dynamic>> messages = {};

  /// The last edit applied to each message.
  final Map<int, String> edits = {};

  /// Who opened each message, by id.
  final Map<int, Set<int>> opens = {};

  /// Whether [user] sees the message [id] as opened.
  bool isOpened(int id, int user) => switch (opens[id]) {
    final opens? =>
      opens.contains(user) ||
          opens.isNotEmpty && messages[id]?['sender_id'] == user,
    null => false,
  };

  /// The message a request's `message_id` or `client_message_id` names.
  Map<String, dynamic>? named(Map<String, Object?> body) =>
      switch ((body['message_id'], body['client_message_id'])) {
        (final int id, _) => messages[id],
        (_, final client) =>
          messages.values
              .where((message) => message['client_message_id'] == client)
              .firstOrNull,
      };

  int readOf(int user) => read[user] ?? 0;
  int unreadOf(int user) => unread[user] ?? 0;
}

final class _Member {
  /// `folder`, `muted_until` and `marked_unread`, as last set.
  final Map<String, Object?> settings = {};
  Map<String, Object?>? draft;
}

final class _Follower {
  _Follower(this.user, this.onInsert, this.onLink);

  final int user;
  final void Function(Map<String, dynamic> row) onInsert;
  final void Function({required bool up}) onLink;
  bool up = false;
}
