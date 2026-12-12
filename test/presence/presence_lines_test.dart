import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// English words, as a host supplies them.
final class _Words implements PresenceWording {
  const _Words();

  @override
  String kind(SendActionKind kind) => switch (kind) {
    SendActionKind.typing => 'typing',
    SendActionKind.uploadingPhoto => 'sending a photo',
    SendActionKind.choosingSticker => 'choosing a sticker',
    _ => kind.value,
  };

  @override
  String someone(String name, SendActionKind kind) => switch (kind) {
    SendActionKind.typing => '$name is typing',
    SendActionKind.uploadingPhoto => '$name is sending photo',
    _ => '$name ${kind.value}',
  };

  @override
  String two(String first, String second) => '$first, $second are typing';

  @override
  String many(String first, String second, int more) =>
      '$first, $second and $more more are typing';

  @override
  String get online => 'online';

  @override
  String lastSeenAt(String time) => 'last seen at $time';

  @override
  String lastSeenYesterdayAt(String time) => 'last seen yesterday at $time';

  @override
  String lastSeenDateAt(String date, String time) => 'last seen $date at $time';

  @override
  String get lastSeenRecently => 'last seen recently';

  @override
  String get lastSeenWithinWeek => 'last seen within a week';

  @override
  String get lastSeenWithinMonth => 'last seen within a month';

  @override
  String get lastSeenLongAgo => 'last seen a long time ago';

  @override
  String members(int count) => '$count members';

  @override
  String membersOnline(int members, int online) =>
      '$members members, $online online';

  @override
  String time(DateTime local, {required bool use24h}) {
    String two(int n) => n.toString().padLeft(2, '0');
    if (use24h) return '${two(local.hour)}:${two(local.minute)}';
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    return '$hour:${two(local.minute)} ${local.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  String dayMonth(DateTime local) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug'];
    final day = local.day.toString().padLeft(2, '0');
    return '${months[local.month - 1]} $day';
  }

  @override
  String fullDate(DateTime local) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)}.${two(local.year % 100)}';
  }
}

const _words = _Words();
const _chat = CachedChatId('c');

SendAction _act(String name, SendActionKind kind) => SendAction(
  chat: _chat,
  user: UserId(name.codeUnitAt(0)),
  name: name,
  kind: kind,
);

ChatActivity _activity(List<(String, SendActionKind)> actions) =>
    ChatActivity([for (final (name, kind) in actions) _act(name, kind)]);

const _typing = SendActionKind.typing;
const _photo = SendActionKind.uploadingPhoto;
const _sticker = SendActionKind.choosingSticker;
const _game = SendActionKind.playingGame;

void main() {
  group('ChatActivityLine.of: kinds × chats × counts', () {
    final table =
        <
          ({
            String name,
            ChatKind chat,
            List<(String, SendActionKind)> actions,
            ChatActivityLine line,
            String? words,
            SendActionIndicatorKind? indicator,
          })
        >[
          (
            name: 'nobody',
            chat: ChatKind.group,
            actions: [],
            line: const ChatActivityLine.none(),
            words: null,
            indicator: null,
          ),
          (
            name: 'direct, typing',
            chat: ChatKind.direct,
            actions: [('Anna', _typing)],
            line: const ChatActivityLine.private(_typing),
            words: 'typing',
            indicator: SendActionIndicatorKind.dots,
          ),
          (
            name: 'direct, a photo',
            chat: ChatKind.direct,
            actions: [('Anna', _photo)],
            line: const ChatActivityLine.private(_photo),
            words: 'sending a photo',
            indicator: SendActionIndicatorKind.upload,
          ),
          (
            name: 'direct, a sticker',
            chat: ChatKind.direct,
            actions: [('Anna', _sticker)],
            line: const ChatActivityLine.private(_sticker),
            words: 'choosing a sticker',
            indicator: SendActionIndicatorKind.eyes,
          ),
          (
            name: 'group, one typing',
            chat: ChatKind.group,
            actions: [('Anna', _typing)],
            line: const ChatActivityLine.one('Anna', _typing),
            words: 'Anna is typing',
            indicator: SendActionIndicatorKind.dots,
          ),
          (
            name: 'group, one sending a photo',
            chat: ChatKind.group,
            actions: [('Anna', _photo)],
            line: const ChatActivityLine.one('Anna', _photo),
            words: 'Anna is sending photo',
            indicator: SendActionIndicatorKind.upload,
          ),
          (
            name: 'group, two of mixed kinds read as typing',
            chat: ChatKind.group,
            actions: [('Anna', _photo), ('Boris', _sticker)],
            line: const ChatActivityLine.two('Anna', 'Boris'),
            words: 'Anna, Boris are typing',
            indicator: SendActionIndicatorKind.dots,
          ),
          (
            name: 'group, three',
            chat: ChatKind.group,
            actions: [('Anna', _typing), ('Boris', _typing), ('Vera', _photo)],
            line: const ChatActivityLine.many('Anna', 'Boris', 1),
            words: 'Anna, Boris and 1 more are typing',
            indicator: SendActionIndicatorKind.dots,
          ),
          (
            name: 'group, five',
            chat: ChatKind.group,
            actions: [
              ('Anna', _typing),
              ('Boris', _typing),
              ('Vera', _typing),
              ('Gleb', _typing),
              ('Dina', _typing),
            ],
            line: const ChatActivityLine.many('Anna', 'Boris', 3),
            words: 'Anna, Boris and 3 more are typing',
            indicator: SendActionIndicatorKind.dots,
          ),
          (
            name: 'group, a game is not shown',
            chat: ChatKind.group,
            actions: [('Anna', _game), ('Boris', _typing)],
            line: const ChatActivityLine.one('Boris', _typing),
            words: 'Boris is typing',
            indicator: SendActionIndicatorKind.dots,
          ),
          (
            name: 'direct, a game alone is nothing',
            chat: ChatKind.direct,
            actions: [('Anna', _game)],
            line: const ChatActivityLine.none(),
            words: null,
            indicator: null,
          ),
          (
            name: 'a channel shows none',
            chat: ChatKind.channel,
            actions: [('Anna', _typing)],
            line: const ChatActivityLine.none(),
            words: null,
            indicator: null,
          ),
        ];
    for (final row in table) {
      test(row.name, () {
        final line = ChatActivityLine.of(
          _activity(row.actions),
          kind: row.chat,
        );
        expect(line, row.line);
        expect(line.words(_words), row.words);
        expect(line.indicator, row.indicator);
        expect(line.isNone, row.words == null);
      });
    }
  });

  test('the indicator of every kind', () {
    expect(
      {
        for (final kind in SendActionKind.values)
          kind: SendActionIndicatorKind.of(kind),
      },
      {
        SendActionKind.typing: SendActionIndicatorKind.dots,
        SendActionKind.recordingVoice: SendActionIndicatorKind.record,
        SendActionKind.recordingRound: SendActionIndicatorKind.round,
        SendActionKind.uploadingPhoto: SendActionIndicatorKind.upload,
        SendActionKind.uploadingVideo: SendActionIndicatorKind.upload,
        SendActionKind.uploadingFile: SendActionIndicatorKind.upload,
        SendActionKind.uploadingAudio: SendActionIndicatorKind.upload,
        SendActionKind.uploadingRound: SendActionIndicatorKind.round,
        SendActionKind.choosingSticker: SendActionIndicatorKind.eyes,
        SendActionKind.playingGame: SendActionIndicatorKind.dots,
        SendActionKind.choosingLocation: SendActionIndicatorKind.dots,
        SendActionKind.choosingContact: SendActionIndicatorKind.dots,
      },
    );
  });

  group('StatusLine.of: the ladder', () {
    // Local times: the ladder reads the device's own calendar.
    final now = DateTime(2026, 3, 5, 14, 30);
    final table =
        <
          ({
            String name,
            DateTime now,
            UserStatus? status,
            StatusLine line,
            String? words24,
            String? words12,
            DateTime? next,
          })
        >[
          (
            name: 'not known',
            now: now,
            status: null,
            line: const StatusLine.unknown(),
            words24: null,
            words12: null,
            next: null,
          ),
          (
            name: 'online until a minute from now',
            now: now,
            status: UserStatus.online(DateTime(2026, 3, 5, 14, 31).toUtc()),
            line: StatusLine.online(DateTime(2026, 3, 5, 14, 31)),
            words24: 'online',
            words12: 'online',
            next: DateTime(2026, 3, 5, 14, 31),
          ),
          (
            name: 'an online whose until passed reads its until',
            now: now,
            status: UserStatus.online(DateTime(2026, 3, 5, 14, 5).toUtc()),
            line: StatusLine.todayAt(DateTime(2026, 3, 5, 14, 5)),
            words24: 'last seen at 14:05',
            words12: 'last seen at 2:05 PM',
            next: DateTime(2026, 3, 6),
          ),
          (
            name: 'today',
            now: now,
            status: UserStatus.offline(DateTime(2026, 3, 5, 0, 1).toUtc()),
            line: StatusLine.todayAt(DateTime(2026, 3, 5, 0, 1)),
            words24: 'last seen at 00:01',
            words12: 'last seen at 12:01 AM',
            next: DateTime(2026, 3, 6),
          ),
          (
            name: 'yesterday, just before midnight',
            now: now,
            status: UserStatus.offline(DateTime(2026, 3, 4, 23, 59).toUtc()),
            line: StatusLine.yesterdayAt(DateTime(2026, 3, 4, 23, 59)),
            words24: 'last seen yesterday at 23:59',
            words12: 'last seen yesterday at 11:59 PM',
            next: DateTime(2026, 3, 6),
          ),
          (
            name: 'yesterday across the year',
            now: DateTime(2026, 1, 1, 0, 30),
            status: UserStatus.offline(DateTime(2025, 12, 31, 23, 50).toUtc()),
            line: StatusLine.yesterdayAt(DateTime(2025, 12, 31, 23, 50)),
            words24: 'last seen yesterday at 23:50',
            words12: 'last seen yesterday at 11:50 PM',
            next: DateTime(2026, 1, 2),
          ),
          (
            name: 'two days ago',
            now: now,
            status: UserStatus.offline(DateTime(2026, 3, 3, 14, 5).toUtc()),
            line: StatusLine.dateAt(DateTime(2026, 3, 3, 14, 5)),
            words24: 'last seen Mar 03 at 14:05',
            words12: 'last seen Mar 03 at 2:05 PM',
            next: DateTime(2026, 3, 3, 14, 5).add(const Duration(days: 365)),
          ),
          (
            name: 'last year within 365 days: day and month',
            now: DateTime(2026, 1, 5, 9),
            status: UserStatus.offline(DateTime(2025, 6, 20, 9).toUtc()),
            line: StatusLine.dateAt(DateTime(2025, 6, 20, 9)),
            words24: 'last seen Jun 20 at 09:00',
            words12: 'last seen Jun 20 at 9:00 AM',
            next: DateTime(2025, 6, 20, 9).add(const Duration(days: 365)),
          ),
          (
            name: 'over 365 days: the full date',
            now: now,
            status: UserStatus.offline(DateTime(2025, 2, 1, 8, 5).toUtc()),
            line: StatusLine.yearDateAt(DateTime(2025, 2, 1, 8, 5)),
            words24: 'last seen 01.02.25 at 08:05',
            words12: 'last seen 01.02.25 at 8:05 AM',
            next: null,
          ),
          (
            name: 'recently',
            now: now,
            status: const UserStatus.recently(),
            line: const StatusLine.recently(),
            words24: 'last seen recently',
            words12: 'last seen recently',
            next: null,
          ),
          (
            name: 'within a week',
            now: now,
            status: const UserStatus.withinWeek(),
            line: const StatusLine.withinWeek(),
            words24: 'last seen within a week',
            words12: 'last seen within a week',
            next: null,
          ),
          (
            name: 'within a month',
            now: now,
            status: const UserStatus.withinMonth(),
            line: const StatusLine.withinMonth(),
            words24: 'last seen within a month',
            words12: 'last seen within a month',
            next: null,
          ),
          (
            name: 'long ago',
            now: now,
            status: const UserStatus.longAgo(),
            line: const StatusLine.longAgo(),
            words24: 'last seen a long time ago',
            words12: 'last seen a long time ago',
            next: null,
          ),
        ];
    for (final row in table) {
      test(row.name, () {
        final line = StatusLine.of(row.status, now: row.now);
        expect(line, row.line);
        expect(line.words(_words, use24h: true), row.words24);
        expect(line.words(_words, use24h: false), row.words12);
        expect(line.nextChange, row.next);
        expect(line.isOnline, row.words24 == 'online');
      });
    }

    test('times are read on the server clock', () {
      // The server runs an hour ahead of the device.
      const offset = Duration(hours: 1);
      final until = now.add(offset).add(const Duration(minutes: 5)).toUtc();

      final online = StatusLine.of(
        UserStatus.online(until),
        now: now,
        serverOffset: offset,
      );
      final ended = StatusLine.of(
        UserStatus.online(until),
        now: now.add(const Duration(minutes: 5)),
        serverOffset: offset,
      );

      expect(online, StatusLine.online(now.add(const Duration(minutes: 5))));
      expect(ended, StatusLine.todayAt(now.add(const Duration(minutes: 5))));
    });
  });

  group('GroupStatusLine.of', () {
    final table = <(ChatOnline?, GroupStatusLine, String?)>[
      (null, const GroupStatusLine.unknown(), null),
      (
        const ChatOnline(members: 12, online: 0),
        const GroupStatusLine.members(12),
        '12 members',
      ),
      (
        const ChatOnline(members: 12, online: 1),
        const GroupStatusLine.members(12),
        '12 members',
      ),
      (
        const ChatOnline(members: 12, online: 3),
        const GroupStatusLine.membersOnline(12, 3),
        '12 members, 3 online',
      ),
      (
        const ChatOnline(members: 3, online: 5),
        const GroupStatusLine.membersOnline(3, 3),
        '3 members, 3 online',
      ),
    ];
    for (final (counts, line, words) in table) {
      test('$counts', () {
        expect(GroupStatusLine.of(counts), line);
        expect(GroupStatusLine.of(counts).words(_words), words);
      });
    }
  });
}
