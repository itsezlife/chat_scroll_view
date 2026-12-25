/// The chat screen shown as a preview (`ChatPreviewScope`): no composer, no
/// bottom fade, the preview header (no back, no search, no more options; a
/// press on the title expands the card, so the title takes no tap), the
/// fade under the header, the page-down kept, nothing read; and all of it
/// back when the preview expands.
///
/// **Seam:** the real chat screen on a generated source, under the app's
/// chrome, inside a preview scope.
library;

import 'package:chat_composer/chat_composer.dart'
    show ComposerBottomFade, ComposerView;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/theme/glass_header_metrics.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_top_fade.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/scroll_to_bottom_button.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatPreviewController, ChatPreviewScope;
import 'package:chrome_foundation/chrome_foundation.dart'
    show PeekExpandsOnLift;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late SoftKeyboardPort$Fake keyboard;
  late ChatPreviewController preview;

  Future<void> pumpPreview(WidgetTester tester) async {
    keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    preview = ChatPreviewController();
    addTearDown(preview.dispose);
    final source = GeneratedChatDataSource(messageCount: 120);
    await tester.pumpWidget(
      dependencies.inject(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AppChrome(
            dependencies: dependencies.chrome,
            child: MessageMarkdownTheme(child: ChatWidthTheme(child: child!)),
          ),
          home: ChatPreviewScope(
            controller: preview,
            child: ChatScreen(
              dependencies: dependencies.chat,
              chatId: const ChatId('chat'),
              chats: ChatRepository$Lab(
                dependencies.chat,
                source: () async => source,
              ),
              softKeyboard: keyboard,
              title: 'Ada',
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // The chat being read: the one no notice shows for.
  bool isRead() =>
      dependencies.notices.visibleChat.value.value == const ChatId('chat');

  testWidgets('in preview: no composer, no fade, the preview header, the '
      'page-down kept, nothing read; its first frame opens the card', (
    tester,
  ) async {
    await pumpPreview(tester);

    expect(find.byType(ChatScrollView), findsOneWidget);
    expect(find.byType(ComposerView), findsNothing);
    expect(find.byType(ComposerBottomFade), findsNothing);
    expect(find.byKey(ChatHeader.backKey), findsNothing);
    expect(find.byKey(ChatHeader.searchKey), findsNothing);
    expect(find.byKey(ChatHeader.menuKey), findsNothing);
    expect(find.byType(ChatScrollToBottomButton), findsOneWidget);
    expect(isRead(), isFalse);
    expect(preview.isReady, isTrue, reason: 'the chat said it is ready');
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<EditableText>()),
    );

    expect(
      find.descendant(
        of: find.byKey(ChatHeader.titleKey),
        matching: find.byType(GestureDetector),
        matchRoot: true,
      ),
      findsNothing,
      reason: 'the title takes no tap: the card expands on it',
    );
    expect(
      find.ancestor(
        of: find.byKey(ChatHeader.titleKey),
        matching: find.byType(PeekExpandsOnLift),
      ),
      findsOneWidget,
    );
    expect(find.byKey(ChatTopFade.fadeKey), findsOneWidget);
    // The title starts at the bar's edge: no back before it.
    expect(
      tester.getRect(find.byKey(ChatHeader.titleKey)).left,
      lessThan(GlassHeaderMetrics.pillHeight),
    );
  });

  testWidgets('expanded: the composer, the header and reading come back', (
    tester,
  ) async {
    await pumpPreview(tester);
    preview.expand();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.byType(ComposerView), findsOneWidget);
    expect(find.byKey(ChatHeader.searchKey), findsOneWidget);
    expect(find.byKey(ChatHeader.menuKey), findsOneWidget);
    expect(isRead(), isTrue);
    expect(find.byKey(ChatTopFade.fadeKey), findsOneWidget);
  });
}
