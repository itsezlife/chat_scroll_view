/// A chat opened with unread messages reads the ones on screen at once: the
/// chat list's count drops, the server gets the read mark, the notification
/// goes, and the count of the page-down control is what is still below. What
/// never was on screen stays unread.
///
/// **Seam:** the app's own initialization with account sync on, over each of
/// the bundled histories a build can open its chats with (the default one
/// among them), the chat list screen, and the demo server's update log.
library;

import 'dart:async';
import 'dart:io';

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_opening_page.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/scroll_to_bottom_button.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/unread_separator.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';

/// The app of one test, on a phone's screen, and the server behind it.
final class _Rig {
  _Rig(this.tester, {this.config = const AppConfig()});

  static const ChatId chat = ChatId('ada');

  final WidgetTester tester;
  final AppConfig config;
  final sink = FakeNotificationSink();
  final storage = FakeKeyValueStore();
  late Dependencies dependencies;

  // The chat's summary as the server has it.
  ChatSummary get server => dependencies.accountSync.summaries.value.firstWhere(
    (summary) => summary.chat == chat,
  );

  // The unread count the chat list shows: the server's under the user's
  // changes that are not confirmed yet.
  int get listed => dependencies.accountSync.localChanges
      .apply(dependencies.accountSync.summaries.value)
      .firstWhere((summary) => summary.chat == chat)
      .unreadCount;

  // What the page-down control counts.
  int get badge => tester
      .widget<ChatScrollToBottomButton>(find.byType(ChatScrollToBottomButton))
      .controller
      .value
      .count;

  Future<void> start({
    Duration latency = Duration.zero,
    String? database,
  }) async {
    rootBundle.clear();
    tester.view
      ..physicalSize = const Size(384, 832)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    dependencies = (await tester.runAsync(
      () => createTestDependencies(
        accountSync: true,
        config: config,
        storage: storage,
        serverLatency: latency,
        databaseDirectory: database == null ? null : () async => database,
        notifications:
            ({
              required strings,
              required policy,
              required store,
              envelope,
              toneUri,
            }) => HeadlessNotifications(sink),
      ),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(start: StartDestination.chatList, softKeyboard: keyboard),
      ),
    );
    await until(
      'the account',
      () => dependencies.accountSync.summaries.value.any(
        (summary) => summary.chat == chat,
      ),
    );
    await _settle();
  }

  Future<void> until(String what, bool Function() met) =>
      SyncedChatList.until(tester, what, met);

  // [count] messages of the peer, on the device when it completes.
  Future<void> post(int count, {String body = 'Unread'}) async {
    late int top;
    for (var i = 0; i < count; i++) {
      top = dependencies.serverLog.postPeer(chat, body: '$body ${i + 1}').id;
    }
    await until('the posted', () => server.topMessage?.id == top);
    await idle();
  }

  Future<void> open() async {
    await tester.tap(find.byKey(const ValueKey<Object>(chat)));
    await shown();
  }

  Future<void> shown() async {
    await until(
      'the chat',
      () => find.byType(ChatScrollView).evaluate().isNotEmpty,
    );
    for (var i = 0; i < 6; i++) {
      await idle();
    }
  }

  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await idle();
  }

  Future<void> idle() async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await _settle();
  }

  // Frames, not pumpAndSettle: the connection's status line animates.
  Future<void> _settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> away({required bool hidden}) async {
    (hidden
            ? const [
                AppLifecycleState.inactive,
                AppLifecycleState.hidden,
                AppLifecycleState.paused,
              ]
            : const [
                AppLifecycleState.hidden,
                AppLifecycleState.inactive,
                AppLifecycleState.resumed,
              ])
        .forEach(tester.binding.handleAppLifecycleStateChanged);
    await idle();
  }

  // The read held for the server is sent as the chat closes; the timers of
  // the run end before the test does.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const chat = _Rig.chat;

  for (final messages in [
    BundledMessages.commentsWithShowcase,
    BundledMessages.comments,
  ]) {
    group('over ${messages.name}', () {
      final config = AppConfig(bundledMessages: messages);

      for (final count in [1, 2, 3, 8]) {
        testWidgets('$count unread, all on screen: all read, and the server '
            'has it', (tester) async {
          final rig = _Rig(tester, config: config);
          await rig.start();
          await rig.post(count);
          expect(rig.listed, count);
          expect(rig.sink.shown, contains(chat));

          await rig.open();
          expect(rig.listed, 0);
          expect(rig.badge, 0);
          // So few open at the tail, which has no separator.
          expect(find.byType(UnreadSeparator), findsNothing);
          expect(rig.sink.shown, isNot(contains(chat)));

          await rig.back();
          await rig.until('the read', () => rig.server.unreadCount == 0);
          expect(rig.server.readInboxMaxId, rig.server.topMessage?.id);
          await rig.close();
        });
      }

      testWidgets('one unread taller than the screen is read as it opens', (
        tester,
      ) async {
        final rig = _Rig(tester, config: config);
        await rig.start();
        await rig.post(1, body: 'word ' * 600);

        await rig.open();
        expect(rig.listed, 0);
        await rig.close();
      });

      for (final count in [30, 100]) {
        testWidgets('$count unread: the ones on screen are read, the rest as '
            'they come into view', (tester) async {
          final rig = _Rig(tester, config: config);
          await rig.start();
          await rig.post(count);

          await rig.open();
          final below = rig.listed;
          expect(below, lessThan(count));
          expect(below, greaterThan(count - 25));
          expect(rig.badge, below);
          expect(find.byType(UnreadSeparator), findsOneWidget);

          await tester.drag(find.byType(ChatScrollView), const Offset(0, -300));
          await rig.idle();
          expect(rig.listed, lessThan(below));
          expect(rig.listed, greaterThan(0));
          expect(rig.badge, rig.listed);
          await rig.close();
        });
      }
    });
  }

  testWidgets('a message that comes at the tail is read, one that comes '
      'scrolled up is not', (tester) async {
    final rig = _Rig(tester);
    await rig.start(latency: const Duration(milliseconds: 150));
    await rig.post(3);
    await rig.open();
    expect(rig.listed, 0);

    await rig.post(1);
    expect(rig.listed, 0);

    await tester.drag(find.byType(ChatScrollView), const Offset(0, 900));
    await rig.idle();
    await rig.post(1);
    expect(rig.listed, 1);
    expect(rig.badge, 1);
    await rig.close();
  });

  testWidgets('nothing is read while the app is away or another page is on '
      'top; what is on screen is, once the chat is seen again', (tester) async {
    final rig = _Rig(tester);
    await rig.start();
    await rig.post(2);
    await rig.open();
    expect(rig.listed, 0);

    await rig.away(hidden: true);
    await rig.post(2);
    expect(rig.listed, 2);
    await rig.away(hidden: false);
    expect(rig.listed, 0);

    final navigator = Navigator.of(tester.element(find.byType(ChatScreen)));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
      ),
    );
    await rig.idle();
    await rig.post(2);
    expect(rig.listed, 2);
    navigator.pop();
    await rig.idle();
    expect(rig.listed, 0);
    await rig.close();
  });

  testWidgets('a chat whose rows come after its page reads them as they land, '
      'not under a page over it', (tester) async {
    for (final covered in [false, true]) {
      final rig = _Rig(tester);
      await rig.start(latency: const Duration(milliseconds: 1500));
      await rig.post(2);

      await tester.tap(find.byKey(const ValueKey<Object>(chat)));
      await rig.until(
        'the page',
        () => find.byType(ChatOpeningPage).evaluate().isNotEmpty,
      );
      await rig._settle();
      expect(find.byType(ChatOpeningPage), findsOneWidget);
      expect(rig.listed, 2);
      final navigator = Navigator.of(
        tester.element(find.byType(ChatOpeningPage)),
      );
      if (covered) {
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
          ),
        );
      }
      await rig.until(
        'the rows',
        () => find
            .byType(ChatScrollView, skipOffstage: false)
            .evaluate()
            .isNotEmpty,
      );
      await rig.idle();
      await rig.idle();
      if (covered) {
        expect(rig.listed, 2);
        navigator.pop();
        await rig.idle();
        await rig.idle();
      }
      expect(rig.listed, 0, reason: 'covered: $covered');

      await rig.back();
      await rig.until('the read', () => rig.server.unreadCount == 0);
      await rig.close();
    }
  });

  testWidgets('opened from its notification, it reads the same', (
    tester,
  ) async {
    final rig = _Rig(tester);
    await rig.start();
    await rig.post(2);
    rig.dependencies.notifications.opens.request(chat);
    await rig.shown();
    expect(rig.listed, 0);
    expect(rig.sink.shown, isNot(contains(chat)));
    await rig.close();
  });

  testWidgets('opened from the device\'s copy before a slow server answers, '
      'the read reaches the server', (tester) async {
    final directory = Directory.systemTemp.createTempSync('read_on_open');
    addTearDown(() => directory.deleteSync(recursive: true));
    final rig = _Rig(tester);
    await rig.start(database: directory.path);
    await rig.open();
    await rig.back();
    await rig.post(3);
    await rig.close();
    await tester.runAsync(() async => rig.dependencies.dispose());

    await rig.start(
      database: directory.path,
      latency: const Duration(milliseconds: 1500),
    );
    expect(rig.listed, 3);
    await rig.open();
    expect(rig.listed, 0);
    await rig.back();
    await rig.until('the read', () => rig.server.unreadCount == 0);
    await rig.close();
  });
}
