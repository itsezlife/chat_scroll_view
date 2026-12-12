import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

final class _Presence implements ChatListPresence {
  final Map<CachedChatId, ValueNotifier<ChatActivity>> activities = {};
  final Map<CachedChatId, ValueNotifier<UserStatus?>> statuses = {};
  final List<CachedChatId> watched = [];

  @override
  ValueListenable<ChatActivity> activityOf(ChatSummary chat) =>
      activities.putIfAbsent(chat.chat, () => ValueNotifier(ChatActivity.none));

  @override
  ValueListenable<UserStatus?>? statusOf(ChatSummary chat) =>
      switch (chat.kind) {
        ChatKind.direct => statuses.putIfAbsent(
          chat.chat,
          () => ValueNotifier(null),
        ),
        _ => null,
      };

  @override
  void Function() watch(ChatSummary chat) {
    watched.add(chat.chat);
    return () => watched.remove(chat.chat);
  }

  void dispose() {
    for (final notifier in [...activities.values, ...statuses.values]) {
      notifier.dispose();
    }
  }
}

SendAction _action(ChatSummary chat, int user, String name) => SendAction(
  chat: chat.chat,
  user: UserId(user),
  name: name,
  kind: SendActionKind.typing,
);

void main() {
  late _Presence presence;
  setUp(() => presence = _Presence());
  tearDown(() => presence.dispose());

  Future<void> pumpRow(
    WidgetTester tester,
    ChatSummary summary, {
    bool saved = false,
  }) => tester.pumpWidget(
    chatListHost(
      ChatListPresenceRow(
        presence: presence,
        chat: summary,
        saved: saved,
        builder: (context, {required activity, required online}) =>
            Text('${activity?.text ?? '-'} / ${online ?? '-'}'),
      ),
      height: 80,
    ),
  );

  testWidgets('watches the chat while built and lets it go after', (
    tester,
  ) async {
    final direct = chat(1);
    await pumpRow(tester, direct);
    expect(presence.watched, [direct.chat]);
    await tester.pumpWidget(const SizedBox());
    expect(presence.watched, isEmpty);
  });

  testWidgets('a direct chat reads its action alone and the dot', (
    tester,
  ) async {
    final direct = chat(1);
    await pumpRow(tester, direct);
    expect(find.text('- / false'), findsOneWidget);
    presence.activities[direct.chat]!.value = ChatActivity([
      _action(direct, 7, 'Anna'),
    ]);
    presence.statuses[direct.chat]!.value = UserStatus.online(DateTime(2100));
    await tester.pump();
    expect(find.text('typing / true'), findsOneWidget);
  });

  testWidgets('a group names its typers and shows no dot', (tester) async {
    final group = chat(2, kind: ChatKind.group);
    await pumpRow(tester, group);
    expect(find.text('- / -'), findsOneWidget);
    presence.activities[group.chat]!.value = ChatActivity([
      _action(group, 7, 'Anna'),
      _action(group, 8, 'Boris'),
    ]);
    await tester.pump();
    expect(find.text('Anna, Boris are typing / -'), findsOneWidget);
  });

  testWidgets('the saved chat reads nothing and watches nothing', (
    tester,
  ) async {
    await pumpRow(tester, chat(3), saved: true);
    expect(find.text('- / -'), findsOneWidget);
    expect(presence.watched, isEmpty);
  });
}
