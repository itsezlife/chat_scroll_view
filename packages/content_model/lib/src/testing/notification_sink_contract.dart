import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What a [NotificationSinkContract] run needs: the sink, and a way to
/// play the user acting on one of its notifications.
final class NotificationSinkHarness {
  /// A harness over [sink]; [respond] makes the platform report
  /// [NoticeResponse] once (a tap, a reply); [close] releases the sink
  /// after the test.
  const NotificationSinkHarness({
    required this.sink,
    required this.respond,
    this.close,
  });

  /// The sink under test.
  final NotificationSink sink;

  /// Plays the user's [response] on the platform.
  final FutureOr<void> Function(NoticeResponse response) respond;

  /// Releases the sink after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [NotificationSink] must have, as a test suite to run
/// against an implementation.
abstract final class NotificationSinkContract {
  /// Runs the [NotificationSink] contract against the harnesses [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<NotificationSinkHarness> Function() create) {
    group('NotificationSink contract', () {
      late NotificationSinkHarness harness;
      NotificationSink sink() => harness.sink;

      setUp(() async => harness = await create());
      tearDown(() async => harness.close?.call());

      const chat = CachedChatId('contract-chat');
      ChatNotices notices(List<int> ids) => ChatNotices(
        chat: chat,
        title: 'Chat',
        notices: [
          for (final id in ids)
            MessageNotice(
              chat: chat,
              messageId: id,
              sender: const NoticeSender(name: 'Anna'),
              chatTitle: 'Chat',
              date: DateTime.utc(2026, 1, 1, 0, 0, id),
              preview: MessagePreview.text('m$id'),
            ),
        ],
      );

      test('a post replaces the chat\'s notification in place', () async {
        await sink().post(notices([1]), alert: const NoticeAlert.system());
        await sink().post(notices([1, 2]), alert: const NoticeAlert.none());
      });

      test('a remove is idempotent, of a chat shown or not', () async {
        await sink().post(notices([1]), alert: const NoticeAlert.none());
        await sink().remove(chat);
        await sink().remove(chat);
        await sink().remove(const CachedChatId('never-shown'));
      });

      test('removeAll and a summary taken away complete', () async {
        await sink().post(notices([1]), alert: const NoticeAlert.none());
        await sink().summarize(const NoticeSummary(messages: 3, chats: 2));
        await sink().summarize(null);
        await sink().removeAll();
      });

      test('alerts without a notification complete', () async {
        await sink().alert(const NoticeAlert.inChat(), chat: chat);
        await sink().alert(
          const NoticeAlert.inApp(
            sound: NoticeSound.standard(),
            vibrate: false,
            preview: false,
          ),
          chat: chat,
        );
      });

      test('a badge of 0 clears it', () async {
        await sink().setBadge(5);
        await sink().setBadge(0);
      });

      test('a response arrives once, and not after the stop', () async {
        final heard = <NoticeResponse>[];
        final stop = sink().listen(heard.add);
        const response = NoticeResponse.opened(chat, messageId: 1);

        await harness.respond(response);
        await Future<void>.delayed(Duration.zero);
        expect(heard, [response]);

        stop();
        stop();
        await harness.respond(response);
        await Future<void>.delayed(Duration.zero);
        expect(heard, [response]);
      });
    });
  }
}
