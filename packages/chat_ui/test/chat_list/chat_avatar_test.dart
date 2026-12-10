import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatListRow;
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

/// One avatar for every surface: the saved chat by the host's one answer
/// (`ChatIdentityScope`), the host's picture over the placeholder, never
/// drawn twice.
void main() {
  bool isSaved(CachedChatId chat) => chat.value == 'self';

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    ChatAvatarBuilder? avatarBuilder,
    bool scope = true,
  }) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: ChromeThemeScope(
        palette: const ChromePalette.light(),
        child: Center(
          child: scope
              ? ChatIdentityScope(
                  isSaved: isSaved,
                  avatarBuilder: avatarBuilder,
                  child: child,
                )
              : child,
        ),
      ),
    ),
  );

  Finder bookmark() => find.byType(ChromeIcon);

  testWidgets('the scope names the saved chat: the bookmark, no initials', (
    tester,
  ) async {
    await pump(
      tester,
      const ChatAvatar(
        chat: 'self',
        title: 'Saved Messages',
        size: 42,
        savedIconSize: ChatAvatar.headerSavedIconSize,
      ),
    );
    expect(bookmark(), findsOneWidget);
    expect(
      tester.widget<ChromeIcon>(bookmark()).size,
      ChatAvatar.headerSavedIconSize,
    );
    expect(find.text('SM'), findsNothing);
    expect(tester.getSize(find.byType(ChatAvatar)), const Size.square(42));
  });

  testWidgets('another chat: its initials on its gradient', (tester) async {
    await pump(tester, const ChatAvatar(chat: 'ada', title: 'Ada Lovelace'));
    expect(bookmark(), findsNothing);
    expect(find.text('AL'), findsOneWidget);
  });

  testWidgets('saved given outright wins over the scope; no scope, not '
      'saved', (tester) async {
    await pump(
      tester,
      const ChatAvatar(chat: 'self', title: 'Saved Messages', saved: false),
    );
    expect(find.text('SM'), findsOneWidget);
    await pump(
      tester,
      const ChatAvatar(chat: 'self', title: 'Saved Messages'),
      scope: false,
    );
    expect(find.text('SM'), findsOneWidget);
  });

  testWidgets('the host picture: drawn over the placeholder with the '
      'version, once; never for the saved chat', (tester) async {
    final calls = <(String, int?)>[];
    Widget picture(
      BuildContext context,
      String chat,
      int? version,
      Widget placeholder,
    ) {
      calls.add((chat, version));
      return Stack(
        children: [
          placeholder,
          const SizedBox(key: Key('pic')),
        ],
      );
    }

    await pump(
      tester,
      const ChatAvatar(chat: 'ada', title: 'Ada', avatarVersion: 3),
      avatarBuilder: picture,
    );
    expect(calls, [('ada', 3)]);
    expect(find.byKey(const Key('pic')), findsOneWidget);
    // The placeholder handed over draws no picture of its own.
    expect(find.text('A'), findsOneWidget);

    calls.clear();
    await pump(
      tester,
      const ChatAvatar(chat: 'self', title: 'Saved Messages'),
      avatarBuilder: picture,
    );
    expect(calls, isEmpty);
    expect(bookmark(), findsOneWidget);

    await pump(
      tester,
      const ChatAvatar(chat: 'ada', title: 'Ada', picture: false),
      avatarBuilder: picture,
    );
    expect(calls, isEmpty);
  });

  testWidgets('a list row with its own builder: the scope\'s picture is not '
      'drawn under it', (tester) async {
    var scopeCalls = 0;
    var rowCalls = 0;
    final chat = ChatSummary(chat: const CachedChatId('ada'), title: 'Ada');
    await tester.pumpWidget(
      chatListHost(
        ChatIdentityScope(
          isSaved: isSaved,
          avatarBuilder: (context, chat, version, placeholder) {
            scopeCalls++;
            return placeholder;
          },
          child: ChatListRowCell(
            row: ChatListRow.of(chat),
            now: chatListNow,
            avatarBuilder: (context, chat, version, placeholder) {
              rowCalls++;
              return placeholder;
            },
          ),
        ),
        height: 120,
      ),
    );
    expect(rowCalls, 1);
    expect(scopeCalls, 0);
  });
}
