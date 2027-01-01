import 'dart:io';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// Strings that are the same word in English and Russian.
const _sameInBoth = {
  // Digits alone.
  'attach.files[date,2026-01-09]',
  'panel.tabLabel[gif]',
  'attach.libraryGif',
  'attach.libraryHighQuality',
  'media.animationKind',
  'media.duration[90s]',
  'media.fileProgress[a,b]',
  'media.fileInfo[size,EXT]',
  'composer.slowModeCountdown[90s]',
};

void main() {
  final presets = {
    'english': ChromeStringsPresets.english,
    'russian': ChromeStringsPresets.russian,
  };

  group('completeness', () {
    for (final entry in presets.entries) {
      test('${entry.key}: every key has a non-empty value', () {
        final snapshot = ChromeStringsSnapshot.of(entry.value);
        expect(snapshot, isNotEmpty);
        for (final item in snapshot.entries) {
          expect(item.value.trim(), isNotEmpty, reason: item.key);
        }
      });
    }

    test('both presets define exactly the same keys', () {
      expect(
        ChromeStringsSnapshot.of(ChromeStringsPresets.russian).keys,
        ChromeStringsSnapshot.of(ChromeStringsPresets.english).keys,
      );
    });

    test('the snapshot lists every member of every group', () {
      // A member added to a group but not to ChromeStringsSnapshot.of would
      // escape the checks above, so compare against the declarations.
      final keys = ChromeStringsSnapshot.of(ChromeStringsPresets.english).keys;
      final groups = {
        'panel': 'lib/src/strings/panel_strings.dart',
        'composer': 'lib/src/strings/composer_strings.dart',
        'semantics': 'lib/src/strings/semantics_strings.dart',
        'formatting': 'lib/src/strings/formatting_strings.dart',
        'editMenu': 'lib/src/strings/edit_menu_strings.dart',
        'packSheet': 'lib/src/strings/pack_sheet_strings.dart',
        'bulletin': 'lib/src/strings/bulletin_strings.dart',
        'attach': 'lib/src/strings/attach_strings.dart',
        'media': 'lib/src/strings/media_strings.dart',
        'presence': 'lib/src/strings/presence_strings.dart',
        'player': 'lib/src/strings/player_strings.dart',
        'playerControls': 'lib/src/strings/player_control_strings.dart',
        'fullPlayer': 'lib/src/strings/full_player_strings.dart',
        'viewOnce': 'lib/src/strings/view_once_strings.dart',
        'soundPicker': 'lib/src/strings/sound_picker_strings.dart',
        'recordSpeech': 'lib/src/strings/record_speech_strings.dart',
        'speech': 'lib/src/strings/speech_strings.dart',
      };
      final field = RegExp(r'^  final [^;]+?\s(\w+);$', multiLine: true);
      for (final group in groups.entries) {
        final declared = field
            .allMatches(File(group.value).readAsStringSync())
            .map((m) => '${group.key}.${m[1]}')
            .toSet();
        expect(declared, isNotEmpty, reason: group.value);
        final listed = keys
            .where((k) => k.startsWith('${group.key}.'))
            .map((k) => k.split('(').first.split('[').first)
            .toSet();
        expect(listed, declared, reason: group.key);
      }
    });

    test('the russian preset is not the english one', () {
      final english = ChromeStringsSnapshot.of(ChromeStringsPresets.english);
      final russian = ChromeStringsSnapshot.of(ChromeStringsPresets.russian);
      for (final key in english.keys.where((k) => !_sameInBoth.contains(k))) {
        expect(russian[key], isNot(english[key]), reason: key);
      }
    });
  });

  group('data-dependent wording', () {
    test('english search result count pluralises', () {
      final s = ChromeStringsPresets.english.semantics;
      expect(s.searchResultCount(0), 'No results');
      expect(s.searchResultCount(1), '1 result');
      expect(s.searchResultCount(2), '2 results');
    });

    test('russian follows the one / few / many rules', () {
      final s = ChromeStringsPresets.russian.semantics;
      expect(s.searchResultCount(1), '1 результат');
      expect(s.searchResultCount(2), '2 результата');
      expect(s.searchResultCount(4), '4 результата');
      expect(s.searchResultCount(5), '5 результатов');
      expect(s.searchResultCount(11), '11 результатов');
      expect(s.searchResultCount(21), '21 результат');
      expect(s.searchResultCount(22), '22 результата');
      expect(s.searchResultCount(111), '111 результатов');
    });

    test('the tones to delete are counted, one of them by its name', () {
      final english = ChromeStringsPresets.english.soundPicker!;
      final russian = ChromeStringsPresets.russian.soundPicker!;
      expect(english.deleteTitle(1), 'Delete tone');
      expect(english.deleteTitle(3), 'Delete 3 tones');
      expect(russian.deleteTitle(3), 'Удалить 3 звука');
      expect(russian.deleteTitle(5), 'Удалить 5 звуков');
      expect(english.deleteText('Bell'), contains('Bell'));
      expect(english.tooLarge(100 * 1024), contains('100 KB'));
      expect(english.tooLong(const Duration(seconds: 5)), contains('5'));
    });

    test('the pack sheet counts follow the English wording', () {
      final s = ChromeStringsPresets.english.packSheet;
      expect(s.addStickers(1), 'Add sticker');
      expect(s.addStickers(20), 'Add 20 stickers');
      expect(s.removeStickers(20), 'Remove 20 stickers');
      expect(s.addEmoji(32), 'Add 32 emoji');
      expect(s.addEmojiPacks(2), 'Add 2 emoji packs');
      expect(s.emojiCount(1), '1 emoji');
      expect(
        s.stickersRemovedInfo('Cats'),
        'Cats is no longer in your stickers.',
      );
      expect(
        s.emojiPacksAddedInfo(3),
        '3 emoji packs have been added to your emoji.',
      );
    });

    test('the russian pack sheet counts follow one / few / many', () {
      final s = ChromeStringsPresets.russian.packSheet;
      expect(s.addStickers(1), 'Добавить 1 стикер');
      expect(s.addStickers(3), 'Добавить 3 стикера');
      expect(s.addStickers(20), 'Добавить 20 стикеров');
      expect(s.removeStickers(21), 'Удалить 21 стикер');
    });

    test('names and page ids are interpolated', () {
      expect(
        ChromeStringsPresets.english.composer.replyTo('Alice'),
        contains('Alice'),
      );
      expect(
        ChromeStringsPresets.russian.composer.replyTo('Алиса'),
        contains('Алиса'),
      );
      expect(
        ChromeStringsPresets.english.semantics.pageSelected('Stickers'),
        contains('Stickers'),
      );
    });

    test('a tab label for an unknown page id falls back to the id', () {
      expect(ChromeStringsPresets.english.panel.tabLabel('custom'), 'custom');
    });

    test('category ids resolve to titles and an unknown one to itself', () {
      expect(
        ChromeStringsPresets.english.panel.categoryTitle('people'),
        'Smileys & People',
      );
      expect(
        ChromeStringsPresets.russian.panel.categoryTitle('people'),
        'Смайлики и люди',
      );
      expect(
        ChromeStringsPresets.english.panel.categoryTitle('custom-set'),
        'custom-set',
      );
    });

    test('the desktop menu keeps its `&` mnemonics', () {
      final e = ChromeStringsPresets.english.editMenu;
      expect(
        [e.undoAction, e.redoAction, e.cutAction, e.copyAction, e.pasteAction],
        ['&Undo', '&Redo', 'Cu&t', '&Copy', '&Paste'],
      );
      expect(e.deleteAction, 'Delete');
      expect(e.selectAllAction, 'Select All');
    });

    test('the desktop formatting rows use the desktop wording', () {
      // Desktop wording of the formatting and paste rows.
      final e = ChromeStringsPresets.english.editMenu;
      expect(e.monospaceAction, 'Monospace');
      expect(e.createLinkAction, 'Create link');
      expect(e.editLinkAction, 'Edit link');
      expect(e.clearFormattingAction, 'Plain text');
      expect(e.pastePlainAction, 'Paste as plain text');
    });

    test(
      'the touch paste row is the desktop client\'s Paste as plain text',
      () {
        expect(
          ChromeStringsPresets.english.composer.pastePlainAction,
          'Paste as plain text',
        );
      },
    );

    test('the menu labels are the English wording', () {
      final f = ChromeStringsPresets.english.formatting;
      expect(
        [
          f.quoteAction,
          f.spoilerAction,
          f.boldAction,
          f.italicAction,
          f.monoAction,
          f.strikethroughAction,
          f.underlineAction,
          f.createLinkAction,
          f.editLinkAction,
          f.removeLinkAction,
          f.codeBlockAction,
          f.bulletListAction,
          f.numberedListAction,
          f.clearFormattingAction,
          f.moreAction,
          f.backAction,
        ],
        [
          'Quote',
          'Spoiler',
          'Bold',
          'Italic',
          'Mono',
          'Strikethrough',
          'Underline',
          'Create Link',
          'Edit Link',
          'Remove Link',
          'Code Block',
          'Bulleted list',
          'Numbered list',
          'Regular',
          'More',
          'Back',
        ],
      );
    });

    test('a numbered list item label carries its number', () {
      expect(
        ChromeStringsPresets.english.formatting.numberedListItem(3),
        contains('3'),
      );
      expect(
        ChromeStringsPresets.russian.formatting.numberedListItem(3),
        contains('3'),
      );
    });

    test('known page ids resolve to their tab names', () {
      expect(ChromeStringsPresets.english.panel.tabLabel('emoji'), 'Emoji');
      expect(
        ChromeStringsPresets.russian.panel.tabLabel('stickers'),
        'Стикеры',
      );
    });
  });

  group('slow mode countdown', () {
    test('formats m:ss with the seconds rounded up', () {
      String format(int ms) =>
          ComposerStrings.minutesSeconds(Duration(milliseconds: ms));
      expect(format(90000), '1:30');
      expect(format(29001), '0:30');
      expect(format(1), '0:01');
      expect(format(0), '0:00');
      expect(format(-5), '0:00');
      expect(format(3600000), '60:00');
    });

    test('is the presets\' default formatter', () {
      expect(
        ChromeStringsPresets.english.composer.slowModeCountdown(
          const Duration(seconds: 5),
        ),
        '0:05',
      );
    });
  });

  group('presence', () {
    test('a send action reads alone in a direct chat, named in a group', () {
      final e = ChromeStringsPresets.english.presence;
      expect(e.typing(null), 'typing');
      expect(e.typing('Anna'), 'Anna is typing');
      expect(e.uploadingPhoto(null), 'sending a photo');
      expect(e.uploadingPhoto('Anna'), 'Anna is sending photo');
      expect(e.choosingSticker('Anna'), 'Anna is choosing a sticker');
      expect(e.twoTyping('Anna', 'Boris'), 'Anna, Boris are typing');
      expect(
        e.manyTyping('Anna', 'Boris', 2),
        'Anna, Boris and 2 more are typing',
      );
      final r = ChromeStringsPresets.russian.presence;
      expect(r.typing(null), 'печатает');
      expect(r.typing('Анна'), 'Анна печатает');
      expect(r.manyTyping('Анна', 'Борис', 3), 'Анна, Борис и ещё 3 печатают');
    });

    test('no line carries a trailing ellipsis', () {
      for (final preset in [
        ChromeStringsPresets.english,
        ChromeStringsPresets.russian,
      ]) {
        final lines = ChromeStringsSnapshot.of(
          preset,
        ).entries.where((e) => e.key.startsWith('presence.'));
        expect(lines, isNotEmpty);
        for (final line in lines) {
          expect(line.value, isNot(endsWith('...')), reason: line.key);
          expect(line.value, isNot(endsWith('…')), reason: line.key);
        }
      }
    });

    test('the status ladder takes formatted times and dates', () {
      final e = ChromeStringsPresets.english.presence;
      expect(e.lastSeenAt('14:05'), 'last seen at 14:05');
      expect(e.lastSeenYesterdayAt('14:05'), 'last seen yesterday at 14:05');
      expect(e.lastSeenDateAt('Mar 05', '14:05'), 'last seen Mar 05 at 14:05');
      expect(
        ChromeStringsPresets.russian.presence.lastSeenAt('14:05'),
        'был(а) в 14:05',
      );
    });

    test("member counts follow each language's plural", () {
      final e = ChromeStringsPresets.english.presence;
      expect(e.members(1), '1 member');
      expect(e.membersOnline(12, 3), '12 members, 3 online');
      final r = ChromeStringsPresets.russian.presence;
      expect(r.members(1), '1 участник');
      expect(r.members(3), '3 участника');
      expect(r.members(11), '11 участников');
      expect(r.membersOnline(21, 2), '21 участник, 2 в сети');
    });
  });

  group('notifications', () {
    test("the summary follows each language's plural", () {
      final e = ChromeStringsPresets.english.notification;
      expect(e.summary(1, 1), '1 new message from 1 chat');
      expect(e.summary(5, 2), '5 new messages from 2 chats');
      final r = ChromeStringsPresets.russian.notification;
      expect(r.summary(1, 1), '1 новое сообщение из 1 чата');
      expect(r.summary(3, 2), '3 новых сообщения из 2 чатов');
      expect(r.summary(11, 21), '11 новых сообщений из 21 чата');
    });

    test('a group names its sender', () {
      final e = ChromeStringsPresets.english.notification;
      expect(e.senderInChat('Anna', 'Team'), 'Anna @ Team');
      expect(e.senderLine('Anna', 'hi'), 'Anna: hi');
    });
  });

  group('the player bar', () {
    final e = ChromeStringsPresets.english.player!;
    final r = ChromeStringsPresets.russian.player!;

    test('tells the speed', () {
      expect(e.normalSpeed, 'Audio will play at normal speed.');
      expect(e.speed('1.5'), 'Audio will play at 1.5x speed.');
      expect(e.doubleSpeed, 'Audio will play two times faster.');
      expect(r.normalSpeed, 'Звук будет проигрываться с обычной скоростью.');
      expect(r.speed('1.5'), 'Звук будет проигрываться со скоростью 1.5x.');
      expect(r.doubleSpeed, 'Звук будет проигрываться в два раза быстрее.');
    });

    test('names the steps of its speed menu', () {
      final names = ChromeStringsPresets.english.playerControls?.speedStep;
      expect(
        [
          for (final speed in const [0.5, 1.0, 1.2, 1.5, 1.7, 2.0])
            names?.call(speed),
        ],
        ['Slow', 'Normal', 'Medium', 'Fast', 'Very fast', 'Super fast'],
      );
      expect(names?.call(1.3), isNull);
    });

    test('says when a message was sent, by the day', () {
      final now = DateTime(2026, 1, 1, 9);
      String english(DateTime sentAt) =>
          e.sentAt(sentAt, now: now, use24h: true);
      expect(english(DateTime(2026, 1, 1, 0, 5)), 'at 00:05');
      expect(english(DateTime(2025, 12, 31, 23)), 'yesterday at 23:00');
      expect(english(DateTime(2025, 12, 26, 13, 32)), '26 Dec at 13:32');
      expect(english(DateTime(2024, 12, 26, 13, 32)), '26 Dec 2024 at 13:32');
      expect(
        e.sentAt(DateTime(2026, 1, 1, 13, 32), now: now, use24h: false),
        'at 1:32 PM',
      );
      expect(
        r.sentAt(DateTime(2026, 1, 1, 13, 32), now: now, use24h: true),
        'в 13:32',
      );
    });
  });
}
