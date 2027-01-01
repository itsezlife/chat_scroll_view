/// The chrome packages' table built from the app's texts.
///
/// **Seam:** [ChromeStringsL10n.of], the texts a screen's chrome shows.
library;

import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_l10n.dart';

void main() {
  final ru = ChromeStringsL10n.of(TestL10n.ru);
  final en = ChromeStringsL10n.of(TestL10n.en);

  test('every key lands in its own field, in both languages', () {
    // The package's own Russian table was written apart from the ARB.
    expect(ChromeStringsSnapshot.of(ru), {
      // The app writes no recording down yet and has no words for it; this
      // filter goes once it does.
      for (final MapEntry(:key, :value) in ChromeStringsSnapshot.of(
        ChromeStringsPresets.russian,
      ).entries)
        if (ru.record?.speech != null || !key.startsWith('recordSpeech.'))
          key: value,
      // The app says these its own way.
      'formatting.clearFormattingAction': 'Очистить форматирование',
      'attach.files[date,2026-01-09]': '09.01.2026',
      'media.size[2048]': '2,0 КБ',
      'media.size[3145728]': '3,0 МБ',
      'media.size[5368709120]': '5,00 ГБ',
    });
    expect(en.panel.copyAction, 'Copy');
    expect(en.chatList.photo, 'Photo');
    expect(en.attach.sendAction, 'Send');
  });

  test('counts take the plural form of their language', () {
    expect(
      [
        for (final n in [1, 3, 5, 11, 21, 104]) ru.packSheet.addStickers(n),
      ],
      [
        'Добавить 1 стикер',
        'Добавить 3 стикера',
        'Добавить 5 стикеров',
        'Добавить 11 стикеров',
        'Добавить 21 стикер',
        'Добавить 104 стикера',
      ],
    );
    expect(en.packSheet.addStickers(1), 'Add sticker');
    expect(en.packSheet.addStickers(21), 'Add 21 stickers');
  });

  test('a spoken language has a name by its tag, in any spelling', () {
    final (ruName, enName) = (ru.media.languageName!, en.media.languageName!);
    expect(ruName('de'), 'немецкий');
    expect(enName('pt-BR'), 'Portuguese');
    expect(enName('YUE_hk'), 'Cantonese');
    expect(enName('xx'), isNull);
    expect(ruName(''), isNull);
  });

  test('dates and times are written as their language writes them', () {
    final date = DateTime(2024, 5, 7, 15, 4);
    expect(ru.chatList.time(date, use24h: true), '15:04');
    expect(en.chatList.time(date, use24h: false), '3:04 PM');
  });

  test('the player says when an item was sent as its language says it', () {
    final now = DateTime(2026, 5, 7, 20);
    String ruAt(DateTime at) => ru.player!.sentAt(at, now: now, use24h: true);
    String enAt(DateTime at) => en.player!.sentAt(at, now: now, use24h: false);
    expect(ruAt(DateTime(2026, 5, 7, 0, 5)), 'в 00:05');
    expect(ruAt(DateTime(2026, 5, 6, 23, 59)), 'вчера в 23:59');
    expect(ruAt(DateTime(2026, 3, 1, 9)), '1 мар. в 09:00');
    expect(ruAt(DateTime(2024, 3, 1, 9)), '1 мар. 2024 в 09:00');
    expect(enAt(DateTime(2026, 5, 6, 15, 4)), 'yesterday at 3:04 PM');
    expect(enAt(DateTime(2024, 3, 1, 9)), '1 Mar 2024 at 9:00 AM');
  });
}
