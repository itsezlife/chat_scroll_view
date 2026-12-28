import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import '../player_bar_rig.dart';

void main() {
  late PlayerBarRig rig;
  setUp(() => rig = PlayerBarRig());
  tearDown(() => rig.bar.dispose());

  Future<void> pumpShell(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.android,
    double width = 400,
    PlayerBarShellBuilder? builder,
    PlayerBarSlots slots = const PlayerBarSlots(),
    Widget child = const Center(child: Text('page')),
  }) async {
    tester.view
      ..physicalSize = Size(width, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: ChromeStringsPresets.english,
        child: ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: MaterialApp(
            home: ChromeTextRoot(
              child: PlayerBarShell(
                bar: rig.bar,
                style: PlayerBarStyle.of(platform),
                panels: platform == SoundPlatform.web
                    ? HeaderPanelPolicy.webApp
                    : HeaderPanelPolicy.androidChat,
                panelStyle: HeaderPanelStyle.androidChat,
                builder: builder,
                slots: slots,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  double height(WidgetTester tester) =>
      tester.getSize(find.byType(HeaderPanelStack)).height;

  testWidgets('a screen entered while something plays has the row open', (
    tester,
  ) async {
    rig.player.play(PlayerBarRig.voice('a'));
    await pumpShell(tester);
    // The row and the card's own 7 on each side, on the first frame.
    expect(height(tester), 36 + 14);
    expect(
      tester
          .state<PlayerBarToggleGlyphState>(find.byType(PlayerBarToggleGlyph))
          .pause,
      1,
    );
    // Only the position is looked at, and that stands.
    await tester.pump(const Duration(milliseconds: 100));
    expect(height(tester), 36 + 14);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('it comes in when something plays, its glyph turning', (
    tester,
  ) async {
    await pumpShell(tester);
    expect(height(tester), 0);
    final page = tester.getCenter(find.text('page'));
    rig.player.play(PlayerBarRig.voice('a'));
    await tester.pump();
    expect(
      tester
          .state<PlayerBarToggleGlyphState>(find.byType(PlayerBarToggleGlyph))
          .pause,
      0,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(height(tester), inExclusiveRange(0, 50));
    await tester.pumpAndSettle();
    expect(height(tester), 50);
    expect(tester.getCenter(find.text('page')).dy, page.dy + 25);
  });

  testWidgets('a page built again on the way leaves the motion alone', (
    tester,
  ) async {
    PlayerBarSlots slots() =>
        PlayerBarSlots(text: (context, view, stock) => stock);
    await pumpShell(tester, slots: slots());
    rig.player.play(PlayerBarRig.voice('a'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final before = height(tester);
    expect(before, lessThan(45));
    await pumpShell(tester, slots: slots());
    await tester.pump();
    expect(height(tester), closeTo(before, 0.01));
    await tester.pumpAndSettle();
    expect(height(tester), 50);
  });

  testWidgets('it goes with what it showed, the line where it was', (
    tester,
  ) async {
    rig.player.play(PlayerBarRig.voice('a'));
    await pumpShell(tester);
    rig.player.voice.position = const Duration(seconds: 5);
    await tester.pump(const Duration(milliseconds: 300));
    PlayerBarProgressLineState line() =>
        tester.state(find.byType(PlayerBarProgressLine));
    final at = line().frame;
    expect(at.rect.width, greaterThan(100));
    rig.bar.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // It stands for a while before it goes.
    expect(height(tester), 50);
    expect(line().frame, at);
    await tester.pumpAndSettle();
    expect(height(tester), 0);
    expect(find.byType(PlayerBarRow), findsNothing);
  });

  testWidgets('the slot names the kind of the row', (tester) async {
    final panel = PlayerBarPanel(bar: rig.bar, style: PlayerBarStyle.ios);
    addTearDown(panel.dispose);
    expect(panel.rows, isEmpty);
    rig.player.play(PlayerBarRig.music('song'));
    expect(panel.rows.single.kind, HeaderPanelKind.playing);
    final id = panel.rows.single.id;
    rig.player.play(PlayerBarRig.voice('a'));
    expect(panel.rows.single.kind, HeaderPanelKind.listening);
    expect(panel.rows.single.id, id);
    expect(panel.rows.single.extent, 40);
  });

  testWidgets('a change that concerns the row alone tells no stack', (
    tester,
  ) async {
    rig.player.play(PlayerBarRig.voice('a'));
    final panel = PlayerBarPanel(bar: rig.bar, style: PlayerBarStyle.android);
    addTearDown(panel.dispose);
    var told = 0;
    panel.addListener(() => told++);
    final row = panel.rows.single;
    rig.bar.toggle();
    expect(told, 0);
    expect(panel.rows.single, same(row));
    rig.bar.close();
    expect(told, 1);
    expect(panel.rows, isEmpty);
  });

  testWidgets('the web has none at a phone width', (tester) async {
    rig.player.play(PlayerBarRig.voice('a'));
    await pumpShell(tester, platform: SoundPlatform.web);
    expect(find.byType(PlayerBarRow), findsNothing);
    expect(height(tester), 0);
    await pumpShell(tester, platform: SoundPlatform.web, width: 1000);
    await tester.pumpAndSettle();
    expect(find.byType(PlayerBarRow), findsOneWidget);
  });

  testWidgets('a host lays the stack out itself', (tester) async {
    rig.player.play(PlayerBarRig.voice('a'));
    await pumpShell(
      tester,
      builder: (context, stack, child) => Column(
        children: [
          Expanded(child: child),
          stack,
        ],
      ),
    );
    expect(tester.getRect(find.byType(HeaderPanelStack)).bottom, 600);
  });

  testWidgets('a host draws a row of its own from the controller alone', (
    tester,
  ) async {
    rig.player.play(PlayerBarRig.voice('a'));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ValueListenableBuilder(
          valueListenable: rig.bar,
          builder: (context, state, _) => switch (state) {
            PlayerBarState$Shown(:final phase, :final item) => GestureDetector(
              onTap: rig.bar.toggle,
              onDoubleTap: rig.bar.close,
              child: Text('${item.key.id} ${phase.name}'),
            ),
            PlayerBarState$Hidden() => const Text('nothing'),
          },
        ),
      ),
    );
    await tester.tap(find.text('a playing'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('a paused'), findsOneWidget);
    rig.bar.close();
    await tester.pump();
    expect(find.text('nothing'), findsOneWidget);
  });

  test('the opener: an item of the open chat is shown in it, the rest go '
      'elsewhere', () {
    final revealed = <String>[];
    final elsewhere = <PlayerBarDestination>[];
    PlayerBarChatOpener<String>(
        owner: 'me/chat',
        messageOf: (key) => key.id == 'odd' ? null : 'm-${key.id}',
        reveal: revealed.add,
        elsewhere: elsewhere.add,
      )
      ..call(PlayerBarDestination.item(PlayerBarRig.voice('a')))
      ..call(PlayerBarDestination.item(PlayerBarRig.voice('odd')))
      ..call(PlayerBarDestination.player(PlayerBarRig.music('song')));
    expect(revealed, ['m-a']);
    expect(elsewhere, hasLength(2));

    PlayerBarChatOpener<String>(
      owner: 'me/other',
      messageOf: (key) => key.id,
      reveal: revealed.add,
      elsewhere: elsewhere.add,
    ).call(PlayerBarDestination.item(PlayerBarRig.voice('a')));
    expect(revealed, hasLength(1));
    expect(elsewhere, hasLength(3));
  });
}
