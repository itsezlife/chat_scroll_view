import 'package:chat_scroll_view_example/src/feature/notifications/data/push_notices.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeNotificationSink sink;
  late PushNotices notices;
  const chat = CachedChatId('ada');

  MessageNotice notice(int id, {bool silent = false}) => MessageNotice(
    chat: chat,
    messageId: id,
    sender: const NoticeSender(name: 'Ada'),
    chatTitle: 'Ada',
    date: DateTime.utc(2026, 12, 11, 12, id),
    silent: silent,
    origin: NoticeOrigin.push,
  );

  setUp(() {
    sink = FakeNotificationSink();
    notices = PushNotices(sink: sink, perChat: 2);
  });

  test(
    'a message posts its chat with an alert; a silent one quietly',
    () async {
      await notices.apply(PushWakeUp.message(notice(1), pts: 1));
      await notices.apply(PushWakeUp.message(notice(2, silent: true), pts: 2));

      expect(
        [for (final post in sink.posts) post.alert],
        [const NoticeAlert.system(), const NoticeAlert.none()],
      );
      expect(sink.shown[chat]!.notices.map((n) => n.messageId), [1, 2]);
    },
  );

  test('a duplicate does nothing', () async {
    await notices.apply(PushWakeUp.message(notice(1), pts: 1));
    await notices.apply(PushWakeUp.message(notice(1), pts: 1));

    expect(sink.posts, hasLength(1));
  });

  test('a chat keeps its newest messages', () async {
    for (final id in [1, 2, 3]) {
      await notices.apply(PushWakeUp.message(notice(id), pts: id));
    }

    expect(notices.shown[chat]!.map((n) => n.messageId), [2, 3]);
  });

  test('a read re-posts quietly what is left, or removes the chat', () async {
    await notices.apply(PushWakeUp.message(notice(1), pts: 1));
    await notices.apply(PushWakeUp.message(notice(2), pts: 2));

    await notices.apply(const PushWakeUp.read(chat, maxId: 1, pts: 3));
    expect(sink.posts.last.alert, const NoticeAlert.none());
    expect(sink.shown[chat]!.notices.single.messageId, 2);

    await notices.apply(const PushWakeUp.read(chat, maxId: 2, pts: 4));
    expect(sink.removals, [chat]);
    expect(notices.shown, isEmpty);
  });

  test('a delete takes its messages away', () async {
    await notices.apply(PushWakeUp.message(notice(1), pts: 1));

    await notices.apply(const PushWakeUp.deleted(chat, ids: [1], pts: 2));

    expect(sink.removals, [chat]);
  });
}
