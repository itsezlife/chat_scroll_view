/// The player's bar over the chat list: what a chat started goes on there,
/// and the bar's text opens the chat at the message.
///
/// **Seam:** the whole `App` over the in-process server with fake engines.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, MediaItemKind;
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('music goes on over the list, whose rows move down for the '
      'bar; its text opens the player, and its chat opens at the message', (
    tester,
  ) async {
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(
        accountSync: true,
        sound: () => SoundPorts(
          platform: SoundPlatform.android,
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

    Future<void> settle([int frames = 20]) async {
      for (var i = 0; i < frames; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(
      dependencies.inject(
        App(start: StartDestination.chatList, softKeyboard: keyboard),
      ),
    );
    await settle();
    final row = find.byKey(const ValueKey<Object>(CachedChatId('ada')));
    final first = tester.getTopLeft(row).dy;

    // The history is read off the test's clock.
    Future<void> opened() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await settle(4);
      }
    }

    await tester.tap(row);
    await opened();
    expect(find.byType(ChatScreen), findsOneWidget);

    final voice = find.byWidgetPredicate(
      (widget) =>
          widget is MessageMediaBubbleLayout &&
          widget.items.any(
            (item) =>
                item.kind == MediaItemKind.audio && !item.lifetime.isLimited,
          ),
    );
    // The chat's own last messages stand under the media.
    for (var i = 0; i < 12 && voice.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ChatScrollView), const Offset(0, 250));
      await settle(4);
    }
    await tester.drag(find.byType(ChatScrollView), const Offset(0, 150));
    await settle(10);
    expect(voice, findsWidgets);
    final rect = tester.getRect(voice.last);
    await tester.tapAt(rect.topLeft + Offset(34, rect.height / 2 - 4));
    await settle();
    expect(find.byType(PlayerBarRow), findsOneWidget);

    await tester.tap(find.byKey(ChatHeader.backKey));
    await settle();
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(PlayerBarRow), findsOneWidget);
    expect(tester.getTopLeft(row).dy, greaterThan(first + 20));

    // Music's text leads to the full player, which says where it is from.
    dependencies.playback.bar.open();
    await settle();
    expect(find.byType(FullPlayerSheet), findsOneWidget);
    expectChromeText(tester, within: find.byType(FullPlayerSheet));

    final music = dependencies.playback.player.music.state.value.item!;
    dependencies.playback.goes!(PlayerBarDestination.item(music));
    await opened();
    expect(find.byType(FullPlayerSheet), findsNothing);
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(voice, findsWidgets, reason: 'the chat went to the message');

    dependencies.playback.bar.close();
    await tester.pumpWidget(const SizedBox());
    await settle();
  });
}
