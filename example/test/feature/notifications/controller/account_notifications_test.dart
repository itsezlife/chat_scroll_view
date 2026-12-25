/// The app composed with account sync and its notifications: a peer's
/// post in the demo log reaches the platform's sink, a read or mute on
/// "another device" takes it away, and the chat being read shows nothing.
///
/// **Seam:** the app's own initialization with account sync on, over the
/// test environment, its notifications drawn by a fake sink.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show TransferEnvelope;

import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNotificationSink sink;
  late Dependencies dependencies;
  final ada = BundledAccount.chats[1].id;

  PlatformNotifications fake({
    required NoticeStrings strings,
    required NotificationPolicy policy,
    required KeyValueStore store,
    TransferEnvelope? envelope,
  }) => HeadlessNotifications(sink);

  // The demo server answers after its latency.
  Future<void> settle(WidgetTester tester) => tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 400)),
  );

  Future<void> start(WidgetTester tester) async {
    sink = FakeNotificationSink();
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true, notifications: fake),
    ))!;
    addTearDown(dependencies.dispose);
    await settle(tester);
    // Hidden: the notice posts as the system's.
    dependencies.notifications!.notifications.foregroundChanged(
      foreground: false,
    );
    sink.clearLog();
  }

  testWidgets('a peer\'s post is posted; a read elsewhere takes it away', (
    tester,
  ) async {
    await start(tester);
    final log = dependencies.accountSync!.log!;

    log.postPeer(ada, body: 'Are you there?');
    await settle(tester);

    final post = sink.posts.single;
    expect(post.chat.chat, ada);
    expect(post.alert, const NoticeAlert.system());
    final id = post.chat.newest.messageId;

    LabBackend(dependencies).server!.markReadByUser(ada, id);
    await settle(tester);

    expect(sink.removals, [ada]);
    expect(sink.shown, isEmpty);
  });

  testWidgets('a muted chat stays quiet, its mention notifies', (tester) async {
    await start(tester);
    final log = dependencies.accountSync!.log!..setMuted(ada, muted: true);
    await settle(tester);

    log.postPeer(ada, body: 'Quiet');
    await settle(tester);
    expect(sink.posts, isEmpty);

    log.postPeer(ada, body: '@you', mention: true);
    await settle(tester);
    expect(sink.posts.single.chat.newest.mention, isTrue);
  });

  testWidgets('the chat being read shows nothing', (tester) async {
    await start(tester);
    final notifications = dependencies.notifications!;
    notifications.notifications.foregroundChanged(foreground: true);
    notifications.visibleChat.shown(ada);

    dependencies.accountSync!.log!.postPeer(ada, body: 'Seen');
    await settle(tester);

    expect(sink.posts, isEmpty);
  });

  testWidgets('a kind turned off on the account is followed and stays '
      'quiet', (tester) async {
    await start(tester);
    final settings = dependencies.notificationSettings!;

    await tester.runAsync(
      () => settings.setKind(
        ChatKind.direct,
        KindNotifySettings(mute: ChatMute.forever),
      ),
    );
    await settle(tester);
    expect(
      dependencies.accountSync!.log!.notifySettings.direct.mute,
      ChatMute.forever,
      reason: 'the demo server keeps it and logs it',
    );

    dependencies.accountSync!.log!.postPeer(ada, body: 'Off');
    await settle(tester);
    expect(sink.posts, isEmpty);
  });
}
