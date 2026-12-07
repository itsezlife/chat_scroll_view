import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Wednesday 9 December 2026, 12:00 local.
  final now = DateTime(2026, 12, 9, 12);

  final table = <String, (DateTime, ChatListDateForm)>{
    'a minute ago: the time': (
      now.subtract(const Duration(minutes: 1)),
      ChatListDateForm.time,
    ),
    'this morning: the time': (
      DateTime(2026, 12, 9, 0, 5),
      ChatListDateForm.time,
    ),
    'yesterday, 15 hours ago: the weekday': (
      DateTime(2026, 12, 8, 21),
      ChatListDateForm.weekday,
    ),
    'two days ago: the weekday': (
      DateTime(2026, 12, 7, 15),
      ChatListDateForm.weekday,
    ),
    'six days ago: the weekday': (
      DateTime(2026, 12, 3, 9),
      ChatListDateForm.weekday,
    ),
    'seven days ago: day and month': (
      DateTime(2026, 12, 2, 9),
      ChatListDateForm.dayMonth,
    ),
    'in the future: day and month': (
      DateTime(2026, 12, 12),
      ChatListDateForm.dayMonth,
    ),
    'a year ago: the full date': (
      DateTime(2025, 12, 9, 11),
      ChatListDateForm.fullDate,
    ),
  };
  for (final MapEntry(key: name, value: (date, form)) in table.entries) {
    test(name, () => expect(ChatListDateForm.of(date, now), form));
  }

  test('yesterday less than 8 hours ago reads as the time', () {
    final late = DateTime(2026, 12, 10, 2);
    expect(
      ChatListDateForm.of(DateTime(2026, 12, 9, 21), late),
      ChatListDateForm.time,
    );
    expect(
      ChatListDateForm.of(DateTime(2026, 12, 9, 17), late),
      ChatListDateForm.weekday,
    );
  });

  group('words', () {
    final english = ChromeStringsPresets.english.chatList;
    final russian = ChromeStringsPresets.russian.chatList;
    final date = DateTime(2026, 1, 5, 9, 7);

    test('time, 24 and 12 hours', () {
      expect(
        ChatListDateForm.time.format(english, date, use24h: true),
        '09:07',
      );
      expect(
        ChatListDateForm.time.format(english, date, use24h: false),
        '9:07 AM',
      );
    });

    test('weekday, day and month, full date in both languages', () {
      expect(
        ChatListDateForm.weekday.format(english, date, use24h: true),
        'Mon',
      );
      expect(
        ChatListDateForm.weekday.format(russian, date, use24h: true),
        'пн',
      );
      expect(
        ChatListDateForm.dayMonth.format(english, date, use24h: true),
        'Jan 05',
      );
      expect(
        ChatListDateForm.dayMonth.format(russian, date, use24h: true),
        '05 янв.',
      );
      expect(
        ChatListDateForm.fullDate.format(english, date, use24h: true),
        '05.01.26',
      );
    });
  });
}
