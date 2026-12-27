/// The player's bar with the folder tabs over the chat list: the parts of
/// the list's header stand one under another, the rows right under the
/// lowest, and what was before the bar is back once it closes.
///
/// **Seam:** the whole `App` over the in-process server (the demo's folders)
/// with fake engines, on a phone held upright (400 by 800).
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFilterId, MediaItemKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_core/testing.dart';
import 'package:mpx_cues/testing.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

const double _bar = 56;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Finder tab(ChatListScope scope) =>
      find.byKey(ChatListFilterTabs.tabKey(scope));

  Future<void> settle(WidgetTester tester, [int frames = 20]) async {
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // The history is read off the test's clock.
  Future<void> opened(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await settle(tester, 4);
    }
  }

  Future<Dependencies> pumpList(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.android,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(
        accountSync: true,
        sound: () => SoundPorts(
          platform: platform,
          hands: FakeSoundHands(),
          samples: null,
          hapticsOf: (_) => FakeHapticPlayer(),
          enginesOf: ({required library, required arbiter}) => PlayerBackends(
            table: PlayerEngineTable.$Android,
            backends: {PlayerEngineKind.system: FakePlayerBackend()},
          ),
        ),
      ),
    ))!;
    addTearDown(dependencies.dispose);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpWidget(
      dependencies.inject(
        App(start: StartDestination.chatList, softKeyboard: keyboard),
      ),
    );
    await opened(tester);
    expect(tab(ChatListScope.main), findsOneWidget);
    return dependencies;
  }

  // Plays a voice message of a chat, then goes back to the list.
  Future<void> play(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey<Object>(CachedChatId('ada'))));
    await opened(tester);
    final voice = find.byWidgetPredicate(
      (widget) =>
          widget is MessageMediaBubbleLayout &&
          widget.items.any(
            (item) =>
                item.kind == MediaItemKind.audio && !item.lifetime.isLimited,
          ),
    );
    for (var i = 0; i < 12 && voice.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ChatScrollView), const Offset(0, 250));
      await settle(tester, 4);
    }
    await tester.drag(find.byType(ChatScrollView), const Offset(0, 150));
    await settle(tester, 10);
    final rect = tester.getRect(voice.last);
    await tester.tapAt(rect.topLeft + Offset(34, rect.height / 2 - 4));
    await settle(tester);
    await tester.tap(find.byKey(ChatHeader.backKey));
    await settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(PlayerBarRow), findsOneWidget);
  }

  Rect glassOf(WidgetTester tester, Type part) => tester.getRect(
    find.descendant(of: find.byType(part), matching: find.byType(GlassSurface)),
  );
  Rect tabs(WidgetTester tester) => glassOf(tester, ChatListFilterTabs);
  Rect bar(WidgetTester tester) => glassOf(tester, HeaderPanelStack);

  double firstRow(WidgetTester tester) => tester
      .widgetList(find.byType(ChatListCell))
      .map((cell) => tester.getTopLeft(find.byWidget(cell)).dy)
      .reduce((a, b) => a < b ? a : b);

  Rect field(WidgetTester tester) =>
      tester.getRect(find.byKey(ChatListScreen.searchFieldKey));

  testWidgets('the bar stands under the tabs and the rows right under the '
      'bar; once it closes everything is where it was', (tester) async {
    final dependencies = await pumpList(tester);
    final before = (field(tester), tabs(tester), firstRow(tester));
    // The rows' distance to what is over them.
    final gap = before.$3 - before.$2.bottom;
    expect(gap, moreOrLessEquals(5.67, epsilon: 0.1));

    await play(tester);
    expect(field(tester), before.$1);
    expect(tabs(tester), before.$2, reason: 'the bar moves no tab');
    expect(bar(tester).top, greaterThan(tabs(tester).bottom));
    expect(bar(tester).top, moreOrLessEquals(_bar + 44 + 50, epsilon: 0.1));
    expect(bar(tester).height, 36);
    expect(
      firstRow(tester) - bar(tester).bottom,
      moreOrLessEquals(6, epsilon: 0.1),
      reason: 'no empty band between the bar and the rows',
    );

    // Another folder's page: the same header over it.
    final shown = (tabs(tester), bar(tester), firstRow(tester));
    await tester.tap(tab(const ChatListScope.filter(ChatFilterId(2))));
    await settle(tester);
    expect((tabs(tester), bar(tester), firstRow(tester)), shown);
    await tester.tap(tab(ChatListScope.main));
    await settle(tester);

    // Closing, frame by frame: the parts never cross and the rows never
    // leave the bar's bottom by more than the room of rest.
    dependencies.playback.bar.close();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find
          .descendant(
            of: find.byType(HeaderPanelStack),
            matching: find.byType(PlayerBarRow),
          )
          .evaluate()
          .isEmpty) {
        continue;
      }
      expect(bar(tester).top, greaterThan(tabs(tester).bottom - 0.01));
      expect(firstRow(tester), greaterThan(tabs(tester).bottom));
    }
    await settle(tester);
    expect(find.byType(PlayerBarRow), findsNothing);
    expect((field(tester), tabs(tester), firstRow(tester)), before);
  });

  testWidgets('scrolled, the tabs and the bar ride up with the band and '
      'stay under the title, one under another', (tester) async {
    final dependencies = await pumpList(tester);
    await play(tester);
    await tester.drag(find.byType(ChatListView).first, const Offset(0, -160));
    await settle(tester);
    // The band is gone: the strip's top is the title's bottom.
    expect(tabs(tester).top, moreOrLessEquals(_bar + 6.666, epsilon: 0.1));
    expect(bar(tester).top, moreOrLessEquals(_bar + 50, epsilon: 0.1));
    // At the top again, the rows start where they did.
    dependencies.playback.bar.close();
    await settle(tester);
    expect(tabs(tester).top, moreOrLessEquals(_bar + 6.666, epsilon: 0.1));
  });

  testWidgets('selecting chats takes the band away: the tabs, the bar and '
      'the rows rise together', (tester) async {
    final dependencies = await pumpList(tester);
    await play(tester);
    final gap = firstRow(tester) - bar(tester).bottom;
    await tester.longPress(
      find.byKey(const ValueKey<Object>(CachedChatId('ada'))),
    );
    await settle(tester);
    expect(tabs(tester).top, moreOrLessEquals(_bar + 6.666, epsilon: 0.1));
    expect(bar(tester).top, moreOrLessEquals(_bar + 50, epsilon: 0.1));
    // The tabs' rise into the field's room goes with the field.
    expect(
      firstRow(tester) - bar(tester).bottom,
      moreOrLessEquals(gap - 4, epsilon: 0.1),
    );
    dependencies.playback.bar.close();
    await settle(tester);
  });

  testWidgets(
    'iOS: the tabs and the bar are rows of one card',
    (tester) async {
      final dependencies = await pumpList(tester, platform: SoundPlatform.ios);
      final alone = bar(tester);
      final before = firstRow(tester);
      expect(alone.height, 40);
      expect(find.byType(ChatListFilterTabs), findsOneWidget);
      await play(tester);
      final strip = tester.getRect(find.byType(ChatListFilterTabs));
      final row = tester.getRect(find.byType(PlayerBarRow));
      expect(bar(tester).topLeft, alone.topLeft);
      expect(row.top, moreOrLessEquals(strip.bottom, epsilon: 0.1));
      expect(
        firstRow(tester) - before,
        moreOrLessEquals(bar(tester).height - 40, epsilon: 0.1),
      );
      dependencies.playback.bar.close();
      await settle(tester);
      expect((bar(tester), firstRow(tester)), (alone, before));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
