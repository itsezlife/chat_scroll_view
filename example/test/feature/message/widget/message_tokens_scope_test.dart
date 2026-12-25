/// **Seam:** `MessageTokensScope` over the message rows: a host restyles
/// them by passing one value.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _bubble(String sender) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: DemoMessageBubble(
      isOutgoing: sender == 'Hixie',
      message: UserChatMessage(
        id: 1,
        sender: sender,
        createdAt: DateTime(2026, 5, 29, 14, 15),
        updatedAt: DateTime(2026, 5, 29, 14, 15),
        content: 'hello',
      ),
    ),
  ),
);

Color _fillOf(WidgetTester tester) => tester
    .widget<ChatMessageChangeTransition>(
      find.byType(ChatMessageChangeTransition),
    )
    .color;

void main() {
  testWidgets('the tokens a host passes fill the bubble', (tester) async {
    const restyled = Color(0xFF00AA55);
    Future<Color> fill(MessageTokens tokens) async {
      await tester.pumpWidget(
        MessageTokensScope(tokens: tokens, child: _bubble('alice')),
      );
      return _fillOf(tester);
    }

    expect(await fill(MessageTokens.dark), const Color(0xFF2A2A2C));
    expect(
      await fill(
        MessageTokens.dark.copyWith(
          incoming: MessageTokens.dark.incoming.copyWith(fill: restyled),
        ),
      ),
      restyled,
    );
  });

  testWidgets('each side has its own fill', (tester) async {
    await tester.pumpWidget(
      MessageTokensScope(tokens: MessageTokens.dark, child: _bubble('Hixie')),
    );

    expect(_fillOf(tester), const Color(0xFF0B81F6));
  });

  testWidgets('without a scope the rows follow the chrome palette', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.light(),
        child: _bubble('alice'),
      ),
    );
    expect(_fillOf(tester), const Color(0xFFFFFFFF));

    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: _bubble('alice'),
      ),
    );
    expect(_fillOf(tester), const Color(0xFF2A2A2C));
  });
}
