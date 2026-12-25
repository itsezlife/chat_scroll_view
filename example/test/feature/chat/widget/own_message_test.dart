/// Whose a message is, is asked once: a message from the session's user is
/// on the user's side, takes the list to it and is not counted as unread,
/// whatever name it shows; one that only shows the user's name is a peer's
/// in all three.
///
/// **Seam:** the chat screen over the app's own initialization, its history
/// a generated one; seen in the rows, the list's place and the page-down's
/// counter.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/scroll_to_bottom_button.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:content_model/content_model.dart' show UserId;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const history = 200;
  late GeneratedChatDataSource source;
  late SelfUser me;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpAwayFromTail(WidgetTester tester) async {
    source = GeneratedChatDataSource(messageCount: history);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    final dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    me = dependencies.account.backend.session.user!;
    await tester.pumpWidget(
      dependencies.inject(
        App(
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () async => source,
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.drag(find.byType(ChatScrollView), const Offset(0, 600));
    await settle(tester);
  }

  void arrive({required String sender, required UserId? senderId}) {
    final now = DateTime.now();
    source.insertMessage(
      ChatMessage$User(
        id: source.nextInsertId,
        sender: sender,
        senderId: senderId,
        createdAt: now,
        updatedAt: now,
        content: 'just now',
      ),
    );
  }

  Finder arrived() => find.byWidgetPredicate(
    (widget) => widget is MessageBubble && widget.message.id == history,
  );

  Finder counter(String count) => find.descendant(
    of: find.byType(ChatScrollToBottomButton),
    matching: find.text(count),
  );

  testWidgets('from the session\'s user, under another name', (tester) async {
    await pumpAwayFromTail(tester);
    arrive(sender: 'My laptop', senderId: me.id);
    await settle(tester);

    expect(arrived(), findsOneWidget, reason: 'the list follows it');
    expect(tester.widget<MessageBubble>(arrived()).isOutgoing, isTrue);
    expect(counter('1'), findsNothing);
  });

  testWidgets('from someone who only shows the user\'s name', (tester) async {
    await pumpAwayFromTail(tester);
    arrive(sender: me.name, senderId: const UserId(77));
    await settle(tester);

    expect(arrived(), findsNothing, reason: 'the reader stays where they are');
    expect(counter('1'), findsOneWidget);

    await tester.tap(find.byType(ChatScrollToBottomButton));
    await settle(tester);
    expect(tester.widget<MessageBubble>(arrived()).isOutgoing, isFalse);
  });
}
