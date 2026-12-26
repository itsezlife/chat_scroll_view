/// A chat's voices on its screen: a press on a row plays it, the row and the
/// bar under the header follow, and the bar's text leads back to the message.
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/sound_layer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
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

  const chat = ChatId('chat');
  late FakePlayerBackend engines;
  late Dependencies dependencies;

  Future<void> settle(WidgetTester tester, [int frames = 20]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pump(WidgetTester tester, {bool canPlay = true}) async {
    engines = FakePlayerBackend();
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    dependencies = (await tester.runAsync(
      () => createTestDependencies(
        accountSync: true,
        sound: () => SoundPorts(
          platform: SoundPlatform.android,
          hands: FakeSoundHands(),
          samples: null,
          hapticsOf: (_) => FakeHapticPlayer(),
          enginesOf: ({required library, required arbiter}) => PlayerBackends(
            table: PlayerEngineTable.$Android,
            backends: {if (canPlay) PlayerEngineKind.system: engines},
          ),
        ),
      ),
    ))!;
    addTearDown(dependencies.dispose);
    final source = GeneratedChatDataSource(messageCount: 60);
    source.upsertMessages([
      for (final (index, sound) in [
        BundledSounds.hello,
        BundledSounds.answer,
      ].indexed)
        ChatMessage.user(
          id: 58 + index,
          sender: 'Ada',
          createdAt: DateTime(2026, 12, 26, 10),
          updatedAt: DateTime(2026, 12, 26, 10),
          content: '',
          hasMedia: true,
          media: [
            MediaItem(
              id: MediaItemId('${58 + index}.0'),
              descriptor: sound.descriptor,
              kind: sound.kind,
              audio: sound.audio,
            ),
          ],
        ),
    ]);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpWidget(
      dependencies.inject(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AppChrome(
            dependencies: dependencies.chrome,
            child: SoundLayer(
              playback: dependencies.playback,
              navigator: () => null,
              openChat: (_) {},
              child: MessageMarkdownTheme(child: ChatWidthTheme(child: child!)),
            ),
          ),
          home: ChatScreen(
            dependencies: dependencies.chat,
            chatId: chat,
            chats: ChatRepository$Lab(
              dependencies.chat,
              source: () async => source,
            ),
            softKeyboard: keyboard,
            title: 'Ada',
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Finder row(int message) => find.byWidgetPredicate(
    (widget) =>
        widget is MessageMediaBubbleLayout && widget.messageId == message,
  );

  Future<void> press(WidgetTester tester, int message) async {
    final rect = tester.getRect(row(message));
    await tester.tapAt(rect.topLeft + Offset(34, rect.height / 2 - 4));
    await settle(tester);
  }

  testWidgets('a press on a voice plays it, the bar comes under the header, '
      'and the mark of an unheard voice goes', (tester) async {
    await pump(tester);
    bool opened(int message) =>
        tester.widget<MessageMediaBubbleLayout>(row(message)).contentOpened;
    expect(opened(58), isFalse);
    expect(find.byType(PlayerBarRow), findsNothing);

    await press(tester, 58);

    expect(engines.live, hasLength(1));
    expect(find.byType(PlayerBarRow), findsOneWidget);
    expect(opened(58), isTrue);
    expect(opened(59), isFalse);
    expectChromeText(tester, within: find.byType(PlayerBarRow));

    dependencies.playback.bar.close();
    await settle(tester);
    expect(find.byType(PlayerBarRow), findsNothing);
  });

  testWidgets('a voice that cannot be played says so in the chat', (
    tester,
  ) async {
    await pump(tester, canPlay: false);

    await press(tester, 58);

    expect(find.text("This file can't be played."), findsOneWidget);
    expect(find.byType(PlayerBarRow), findsNothing);
  });
}
