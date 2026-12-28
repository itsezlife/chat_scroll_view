/// The full player's presets, one test per value of the table.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

void main() {
  const presets = SoundPlatform.values;
  FullPlayerPolicy of(SoundPlatform platform) => FullPlayerPolicy.of(platform);

  /// Holds [read] of each preset, in the table's order of columns.
  void values<T>(
    String name,
    T Function(FullPlayerPolicy policy) read, {
    required T android,
    required T ios,
    required T desktop,
    required T web,
  }) => test(name, () {
    expect(read(of(SoundPlatform.android)), android, reason: 'android');
    expect(read(of(SoundPlatform.ios)), ios, reason: 'ios');
    expect(read(of(SoundPlatform.desktop)), desktop, reason: 'desktop');
    expect(read(of(SoundPlatform.web)), web, reason: 'web');
  });

  group('V-39, R4: the form', () {
    for (final width in ChromeWidthClass.values) {
      for (final input in ChromeInputClass.values) {
        final isPanel =
            input == ChromeInputClass.mouse &&
            width != ChromeWidthClass.compact;
        final form = isPanel ? FullPlayerForm.panel : FullPlayerForm.sheet;
        values(
          '${width.name}, ${input.name}',
          (policy) => policy.form.of(width, input),
          android: form,
          ios: form,
          desktop: form,
          web: FullPlayerForm.none,
        );
      }
    }
  });

  test('M-13, M-18 to M-20: the queue\'s own rules', () {
    for (final (platform, queue) in [
      (SoundPlatform.android, PlaybackQueuePolicy.$Android),
      (SoundPlatform.ios, PlaybackQueuePolicy.$IOS),
      (SoundPlatform.desktop, PlaybackQueuePolicy.$Desktop),
      (SoundPlatform.web, PlaybackQueuePolicy.$Web),
    ]) {
      expect(of(platform).queue, same(queue.music), reason: platform.name);
    }
  });

  const everyOrder = [
    PlaybackOrder.normal,
    PlaybackOrder.reversed,
    PlaybackOrder.shuffled,
  ];
  const allFirst = [PlaybackRepeat.off, PlaybackRepeat.all, PlaybackRepeat.one];
  const oneFirst = [PlaybackRepeat.off, PlaybackRepeat.one, PlaybackRepeat.all];
  values(
    'M-14: orders',
    (policy) => policy.queue.orders,
    android: everyOrder,
    ios: everyOrder,
    desktop: everyOrder,
    web: const [PlaybackOrder.normal],
  );
  values(
    'M-16: repeats',
    (policy) => policy.queue.repeats,
    android: allFirst,
    ios: oneFirst,
    desktop: oneFirst,
    web: allFirst,
  );
  values(
    'M-14, M-16: the active one again resets',
    (policy) => policy.resetsWhenChosenAgain,
    android: true,
    ios: false,
    desktop: false,
    web: false,
  );
  values(
    'M-09, M-25: a line, heard while it is held',
    (policy) => policy.seek?.isSilent,
    android: false,
    ios: false,
    desktop: null,
    web: null,
  );
  values(
    'M-24, M-25: previous and next, repeat',
    (policy) => (policy.hasSteps, policy.hasRepeat),
    android: (true, true),
    ios: (true, true),
    desktop: (false, false),
    web: (false, false),
  );
  values(
    'M-21: speed from',
    (policy) => policy.speedFrom?.inMinutes,
    android: 10,
    ios: 10,
    desktop: null,
    web: null,
  );
  values<Object?>(
    'M-21: the bar\'s speed button and menu',
    (policy) => policy.speed,
    android: PlayerBarPolicy.android.speed,
    ios: PlayerBarPolicy.ios.speed,
    desktop: null,
    web: null,
  );
  values(
    'M-25: closes under a voice',
    (policy) => policy.closesUnderVoice,
    android: true,
    ios: false,
    desktop: true,
    web: false,
  );
  values(
    'M-26: a list from so many items',
    (policy) => policy.list?.leastItems,
    android: 2,
    ios: 1,
    desktop: 1,
    web: null,
  );
  values(
    'M-26: newest first, turned with the order',
    (policy) => (policy.list?.isNewestFirst, policy.list?.turnsWithOrder),
    android: (true, true),
    ios: (true, false),
    desktop: (true, false),
    web: (null, null),
  );
  values(
    'M-26: a list of another account\'s item',
    (policy) => policy.list?.listsElsewhere,
    android: true,
    ios: true,
    desktop: false,
    web: null,
  );
  values(
    'M-26: search, after what and up to where',
    (policy) => switch (policy.list?.search) {
      final search? => (search.after.inMilliseconds, search.upTo),
      null => null,
    },
    android: (300, 2000),
    ios: null,
    desktop: null,
    web: null,
  );
  values(
    'M-26: a page is asked for within so many rows',
    (policy) => policy.list?.pagesWithin,
    android: 10,
    ios: 10,
    desktop: 10,
    web: null,
  );
  values(
    'M-27: actions',
    (policy) => policy.actions.toList(),
    android: const [
      FullPlayerAction.forward,
      FullPlayerAction.share,
      FullPlayerAction.save,
      FullPlayerAction.showInChat,
    ],
    ios: const [FullPlayerAction.share],
    desktop: const <FullPlayerAction>[],
    web: const <FullPlayerAction>[],
  );
  values(
    'M-26: a panel goes after a leave, and after an action',
    (policy) => (
      policy.panel.leavesAfter.inMilliseconds,
      policy.panel.leavesAfterAction.inSeconds,
    ),
    android: (300, 3),
    ios: (300, 3),
    desktop: (300, 3),
    web: (300, 3),
  );

  test('every platform has a preset', () {
    expect({for (final platform in presets) of(platform)}, hasLength(4));
  });

  group('the search finds', () {
    const facts = PlayerBarFacts();
    PlayerBarFacts track(String title, String performer, String file) =>
        PlayerBarFacts(
          item: MediaItemFixtures.audio(
            title: title,
            performer: performer,
            fileName: file,
          ),
        );
    const match = FullPlayerMatch$Contains();

    test('a part of the title, the performer or the file, in any case', () {
      final song = track('Morning', 'The Larks', 'a-17.mp3');
      for (final query in ['mORN', 'larks', '17']) {
        expect(match.matches(query, song), isTrue, reason: query);
      }
      expect(match.matches('evening', song), isFalse);
      expect(match.matches('a', facts), isFalse);
    });

    test('the query in the other script', () {
      final translit = FullPlayerMatch$Contains(
        transliterate: (query) => query == 'утро' ? 'utro' : null,
      );
      expect(translit.matches('утро', track('Utro', '', '')), isTrue);
      expect(translit.matches('день', track('Utro', '', '')), isFalse);
    });
  });
}
