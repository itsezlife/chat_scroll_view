/// The app composed with account sync and its notifications: a peer's
/// post in the demo log reaches the platform's sink, a read or mute on
/// "another device" takes it away, and the chat being read shows nothing.
///
/// **Seam:** the app's own initialization with account sync on, over the
/// test environment, its notifications drawn by a fake sink.
library;

import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_replies.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show TransferEnvelope;

import '../../../support/test_dependencies.dart';
import '../../../support/test_outbox.dart';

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
    NoticeToneUri? toneUri,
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
    dependencies.notices.notifications.foregroundChanged(foreground: false);
    sink.clearLog();
  }

  testWidgets('a peer\'s post is posted; a read elsewhere takes it away', (
    tester,
  ) async {
    await start(tester);
    final log = dependencies.serverLog;

    log.postPeer(ada, body: 'Are you there?');
    await settle(tester);

    final post = sink.posts.single;
    expect(post.chat.chat, ada);
    // On a desktop the app plays the sound itself.
    expect(post.alert, const NoticeAlert.system(sound: NoticeSound.none()));
    final id = post.chat.newest.messageId;

    LabBackend(dependencies.account).server!.markReadByUser(ada, id);
    await settle(tester);

    expect(sink.removals, [ada]);
    expect(sink.shown, isEmpty);
  });

  testWidgets('a muted chat stays quiet, its mention notifies', (tester) async {
    await start(tester);
    final log = dependencies.serverLog..setMuted(ada, muted: true);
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
    final notifications = dependencies.notices;
    notifications.notifications.foregroundChanged(foreground: true);
    notifications.visibleChat.shown(ada);

    dependencies.serverLog.postPeer(ada, body: 'Seen');
    await settle(tester);

    expect(sink.posts, isEmpty);
  });

  testWidgets('a kind turned off on the account is followed and stays '
      'quiet', (tester) async {
    await start(tester);
    final settings = dependencies.notificationSettings;

    await tester.runAsync(
      () => settings.setKind(
        ChatKind.direct,
        KindNotifySettings(mute: ChatMute.forever),
      ),
    );
    await settle(tester);
    expect(
      dependencies.serverLog.notifySettings.direct.mute,
      ChatMute.forever,
      reason: 'the demo server keeps it and logs it',
    );

    dependencies.serverLog.postPeer(ada, body: 'Off');
    await settle(tester);
    expect(sink.posts, isEmpty);
  });

  testWidgets('a reply to a chat not opened this run is sent, its row in the '
      'chat when it opens', (tester) async {
    await start(tester);
    dependencies.serverLog.postPeer(ada, body: 'Are you there?');
    await settle(tester);
    final chat = dependencies.account.outbox.chat(ada);
    expect(chat.bindingOrNull, isNull, reason: 'nothing opened it');

    await tester.runAsync(() async {
      sink.respond(
        NoticeResponse.replied(
          ada,
          toMessage: sink.posts.single.chat.newest.messageId,
          text: 'On my way',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });

    final opened = (await tester.runAsync(
      () => dependencies.account.chats.open(
        ada,
        kind: ChatDeliveryKind.privateChat,
      ),
    ))!;
    final newest = opened.source.getMessage(opened.source.newestKnownId!);
    expect(newest?.text, 'On my way');
    expect(chat.bindingOrNull, isNotNull);
  });

  test('a reply to a chat whose messages cannot be read is reported, and '
      'sends nothing', () async {
    final transfers = FakeOutboxTransfers();
    final outbox = TestOutbox.over(transfers);
    addTearDown(outbox.dispose);
    final reported = <Object>[];
    final onError = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = onError);

    await NoticeReplies(
      chats: _Unreadable(),
      outbox: outbox,
      kindOf: (_) => ChatDeliveryKind.privateChat,
    ).send(ada, 'On my way');

    expect(reported, [isA<StateError>()]);
    expect(transfers.jobs, isEmpty);
  });
}

/// Chats whose server cannot be reached.
final class _Unreadable implements ChatRepository {
  @override
  bool get outlivesLaunch => true;

  @override
  Future<OpenedChat> open(
    ChatId chatId, {
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
  }) async => throw StateError('no network');
}
