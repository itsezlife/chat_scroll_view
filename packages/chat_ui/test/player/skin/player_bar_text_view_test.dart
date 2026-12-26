import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  testWidgets('a voice is its sender, strong, and when it was sent', (
    tester,
  ) async {
    final theme = ChromeThemeData.fromPalette(const ChromePalette.dark());
    final rig = await PlayerBarSkinRig.pump(tester, theme: theme);
    expect(rig.words, contains('Ada at 13:32'));
    final runs = rig.runsOf('Ada at 13:32');
    expect(runs.first.text, 'Ada');
    expect(runs.first.style?.fontWeight, FontWeight.w500);
    expect(runs.first.style?.color, theme.playerBar.strong);
    expect(runs.last.style?.color, theme.playerBar.title);
    expect(runs.first.style?.fontSize, 15);
    expectChromeText(tester);
  });

  testWidgets('a line too long loses its middle, a song its end', (
    tester,
  ) async {
    final rig = await PlayerBarSkinRig.pump(
      tester,
      facts: PlayerBarFacts(
        sender: 'Ada of the very long name that no bar has the room for',
        sentAt: DateTime(2026, 1, 1, 13, 32),
      ),
    );
    final voice = rig.words.first;
    expect(voice, startsWith('Ada'));
    expect(voice, contains('…'));
    expect(voice, endsWith('13:32'));

    final song = PlayerBarRig.music('song');
    rig.rig.facts[song.key] = FactsNotifier(
      PlayerBarSkinRig.track(
        'An orchestra',
        'A symphony with a name that goes on and on and on and on',
      ),
    );
    rig.rig.player.voice.close();
    rig.rig.player.play(song);
    await tester.pumpAndSettle();
    expect(rig.words.first, startsWith('An orchestra - A symphony'));
    final text = tester.widget<RichText>(find.byType(RichText).first);
    expect(text.overflow, TextOverflow.ellipsis);
  });

  testWidgets('iOS has a second line, smaller and in another colour', (
    tester,
  ) async {
    final rig = await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.ios,
    );
    expect(rig.words, containsAll(<String>['Ada', 'Voice message']));
    final tokens = PlayerBarTokens.fromPalette(const ChromePalette.light());
    expect(rig.runsOf('Voice message').single.style?.fontSize, 10);
    expect(rig.runsOf('Voice message').single.style?.color, tokens.time);
  });

  testWidgets('beside Android the first line is all in the strong colour', (
    tester,
  ) async {
    final theme = ChromeThemeData.fromPalette(const ChromePalette.dark());
    for (final platform in SoundPlatform.values) {
      final rig = await PlayerBarSkinRig.pump(
        tester,
        platform: platform,
        theme: theme,
        item: PlayerBarRig.music('song'),
        facts: PlayerBarSkinRig.track('Ada', 'A song'),
        width: 700,
      );
      final title = rig.words.firstWhere((words) => words.contains('A song'));
      expect(
        rig.runsOf(title).last.style?.color,
        platform == SoundPlatform.android
            ? theme.playerBar.title
            : theme.playerBar.strong,
        reason: platform.name,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the running time goes on by itself', (tester) async {
    final rig = await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.web,
    );
    expect(rig.words, contains('0:00 • at 13:32'));
    rig.rig.player.voice.position = const Duration(seconds: 3);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(rig.words, contains('0:03 • at 13:32'));
  });

  testWidgets('the desktop has it aside: the length until it runs', (
    tester,
  ) async {
    final rig = await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.desktop,
      width: 800,
    );
    expect(rig.words, contains('0:10'));
    rig.rig.player.voice.position = const Duration(seconds: 3);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(rig.words, contains('0:03'));
  });

  group('the next song', () {
    Future<PlayerBarSkinRig> pumpSongs(WidgetTester tester) async {
      final songs = [PlayerBarRig.music('one'), PlayerBarRig.music('two')];
      final rig = await PlayerBarSkinRig.pump(
        tester,
        item: songs.first,
        queue: PlaybackList(songs),
        facts: PlayerBarSkinRig.track('Ada', 'One'),
      );
      rig.rig.facts[songs.last.key] = FactsNotifier(
        PlayerBarSkinRig.track('Ada', 'Two'),
      );
      return rig;
    }

    testWidgets('comes in over 300 ms, both titles seen on the way', (
      tester,
    ) async {
      final rig = await pumpSongs(tester);
      rig.rig.player.music.next();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final line = tester.state<PlayerBarSwitchingLineState>(
        find.byType(PlayerBarSwitchingLine),
      );
      expect(line.frame, isNot(PlayerBarTextFrame.rest));
      expect(line.frame.oldAlpha, closeTo(0.5, 0.01));
      await tester.pump(const Duration(milliseconds: 160));
      expect(line.frame, PlayerBarTextFrame.rest);
      expect(rig.words.first, 'Ada - Two');
    });

    testWidgets('comes at once where the style has no motion for it', (
      tester,
    ) async {
      final rig = await pumpSongs(tester);
      rig.setStyle(PlayerBarStyle.android.copyWith(textSwitch: () => null));
      await tester.pump();
      rig.rig.player.music.next();
      await tester.pump();
      final line = tester.state<PlayerBarSwitchingLineState>(
        find.byType(PlayerBarSwitchingLine),
      );
      expect(line.frame, PlayerBarTextFrame.rest);
      expect(rig.words.first, 'Ada - Two');
    });
  });
}
