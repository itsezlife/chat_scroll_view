/// What the chat's screen shows from the tap on, before its messages are
/// there: its header whole and working, whichever way the chat was opened and
/// however its open ends.
library;

import 'dart:async';

import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_search_field.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatAvatar, ChatOpeningArea, HeldOpenPolicy;
import 'package:chrome_foundation/chrome_foundation.dart' show PeekTiming;
import 'package:chrome_foundation/testing.dart' show expectChromeText;
import 'package:content_model/content_model.dart'
    show CachedChatId;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SoftKeyboardPort$Fake keyboard;
  late Dependencies dependencies;

  setUp(() => keyboard = SoftKeyboardPort$Fake());
  tearDown(() async => keyboard.dispose());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // The app on its chat list; [requested] is a chat a notification asked for.
  Future<void> pumpList(
    WidgetTester tester,
    ChatFixtureLoader load, {
    CachedChatId? requested,
  }) async {
    // The bundle keeps what it read as futures of the test that read them
    // first, which never complete in another test's clock: read afresh.
    rootBundle.clear();
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    if (requested != null) {
      dependencies.notifications.opens.request(requested);
    }
    await tester.pumpWidget(
      dependencies.inject(
        App(
          start: StartDestination.chatList,
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(dependencies.chat, source: load),
        ),
      ),
    );
    await SyncedChatList.load(tester);
  }

  // The app on one chat of which it has the id and nothing else.
  Future<void> pumpChat(WidgetTester tester, ChatFixtureLoader load) async {
    rootBundle.clear();
    dependencies = (await tester.runAsync(
      () => createTestDependencies(
        config: const AppConfig(bundledMessages: BundledMessages.comments),
        outboxTransfers: FakeOutboxTransfers(),
      ),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(dependencies.chat, source: load),
        ),
      ),
    );
  }

  final chat = find.byType(ChatScreen, skipOffstage: false);
  final back = find.byKey(ChatHeader.backKey);
  final search = find.byKey(ChatHeader.searchKey);
  final menu = find.byKey(ChatHeader.menuKey);
  final spinner = find.byKey(ChatOpeningArea.spinnerKey);
  final skeleton = find.byKey(ChatOpeningArea.skeletonKey);
  final settings = find.text(TestL10n.en.pageSettings);
  final first = BundledAccount.chats.first;

  double progress(WidgetTester tester) =>
      ModalRoute.of(tester.element(chat))!.animation!.value;

  // Pumps to the first frame the pushed chat is seen in.
  Future<void> untilShown(WidgetTester tester) async {
    const frame = Duration(milliseconds: 4);
    var held = Duration.zero;
    await tester.pump();
    while (progress(tester) == 0) {
      expect(held, lessThanOrEqualTo(HeldOpenPolicy.timeout + frame));
      await tester.pump(frame);
      held += frame;
    }
  }

  void expectHeader(WidgetTester tester, String title, {bool pushed = true}) {
    expect(back, pushed ? findsOneWidget : findsNothing);
    final name = find.byKey(ChatHeader.titleKey);
    expect(name, findsOneWidget);
    expect(
      find.descendant(of: name, matching: find.text(title)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: name, matching: find.byType(ChatAvatar)),
      findsOneWidget,
    );
    expect(menu, findsOneWidget);
  }

  Future<ChatDataSource> never() => Completer<ChatDataSource>().future;

  group('the header is there on the first frame of a chat', () {
    testWidgets('opened from the list, its server slow', (tester) async {
      await pumpList(tester, never);
      await tester.tap(SyncedChatList.row(first.id));
      await untilShown(tester);
      expectHeader(tester, first.title);
      expect(search, findsOneWidget);
      expect(find.byType(ComposerView), findsOneWidget);
      expect(find.byType(ChatScrollView), findsNothing);
      await settle(tester);
      expectHeader(tester, first.title);
    });

    testWidgets('opened from the list, its rows on the device', (tester) async {
      final source = GeneratedChatDataSource(messageCount: 200);
      await pumpList(tester, () async => source);
      await tester.tap(SyncedChatList.row(first.id));
      await untilShown(tester);
      expectHeader(tester, first.title);
      expect(search, findsOneWidget);
      expect(find.byType(ChatScrollView), findsOneWidget);
      await settle(tester);
    });

    testWidgets('opened from a notification', (tester) async {
      final asked = BundledAccount.chats[1];
      await pumpList(tester, never, requested: asked.id);
      await settle(tester);
      expectHeader(tester, asked.title);
      expect(search, findsOneWidget);
    });

    testWidgets('known by its id alone', (tester) async {
      await pumpChat(tester, never);
      expectHeader(tester, TestL10n.en.chatFallbackTitle, pushed: false);
      expect(search, findsOneWidget);
      await settle(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('whose open failed', (tester) async {
      await pumpList(tester, () async => throw StateError('refused'));
      await tester.tap(SyncedChatList.row(first.id));
      await untilShown(tester);
      expectHeader(tester, first.title);
      expect(find.text(TestL10n.en.actionRetry), findsOneWidget);
      await settle(tester);
    });
  });

  group('while the chat opens', () {
    for (final (platform, group, person) in [
      (TargetPlatform.android, skeleton, spinner),
      (TargetPlatform.iOS, skeleton, spinner),
    ]) {
      testWidgets('its messages alone wait on a phone-wide window, as '
          '${platform.name} has it', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        tester.view
          ..physicalSize = const Size(400, 850)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final (kind, form) in [
          (ChatDeliveryKind.group, group),
          (ChatDeliveryKind.privateChat, person),
        ]) {
          final seed = BundledAccount.chats.firstWhere((c) => c.kind == kind);
          await pumpList(tester, never, requested: seed.id);
          await settle(tester);
          expectHeader(tester, seed.title);
          expect(find.byType(ComposerView), findsOneWidget);
          for (final each in [skeleton, spinner]) {
            expect(each, each == form ? findsOneWidget : findsNothing);
          }
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        }
        debugDefaultTargetPlatformOverride = null;
      });
    }

    testWidgets('nothing stands for its messages on a desktop', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await pumpChat(tester, never);
      await settle(tester);
      expectHeader(tester, TestL10n.en.chatFallbackTitle, pushed: false);
      expect(find.byType(ComposerView), findsOneWidget);
      expect(spinner, findsNothing);
      expect(skeleton, findsNothing);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('a burst on the back leaves it once', (tester) async {
      await pumpList(tester, never);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      for (var i = 0; i < 4; i++) {
        await tester.tap(back, warnIfMissed: false);
      }
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(back, warnIfMissed: false);
      await settle(tester);
      expect(chat, findsNothing);
      expect(SyncedChatList.row(first.id), findsOneWidget);
    });

    testWidgets('a back is refused while it slides in, and one more as it '
        'slides out does not leave the list, the chat landing meanwhile', (
      tester,
    ) async {
      final read = Completer<ChatDataSource>();
      await pumpList(tester, () => read.future);
      await tester.tap(SyncedChatList.row(first.id));
      await untilShown(tester);
      await tester.tap(back, warnIfMissed: false);
      await settle(tester);
      expect(chat, findsOneWidget);

      await tester.tap(back);
      await tester.pump(const Duration(milliseconds: 16));
      read.complete(GeneratedChatDataSource(messageCount: 200));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tap(back, warnIfMissed: false);
      await settle(tester);
      expect(chat, findsNothing);
      expect(SyncedChatList.row(first.id), findsOneWidget);
    });

    testWidgets("the system's back leaves it", (tester) async {
      await pumpList(tester, never);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      expect(back, findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(chat, findsNothing);
    });

    testWidgets('a burst on more options opens one menu, which a back closes '
        'alone', (tester) async {
      await pumpList(tester, never);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      final at = tester.getCenter(menu);
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(at);
      }
      await settle(tester);
      expect(settings, findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(settings, findsNothing);
      expect(chat, findsOneWidget);
      expectHeader(tester, first.title);
    });

    testWidgets('a menu open as the chat lands stays, and its row works', (
      tester,
    ) async {
      final read = Completer<ChatDataSource>();
      await pumpList(tester, () => read.future);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      await tester.tap(menu);
      await settle(tester);
      expect(settings, findsOneWidget);

      read.complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      expect(find.byType(ChatScrollView), findsOneWidget);
      expect(settings, findsOneWidget);
      await tester.tap(settings);
      await settle(tester);
      expect(find.byType(SettingsPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(chat, findsOneWidget);
    });

    testWidgets('a burst on search opens it once the chat lands', (
      tester,
    ) async {
      final read = Completer<ChatDataSource>();
      await pumpList(tester, () => read.future);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      for (var i = 0; i < 4; i++) {
        await tester.tap(search);
      }
      await settle(tester);
      expect(find.byType(ChatSearchField), findsNothing);

      read.complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      expect(find.byType(ChatSearchField), findsOneWidget);
      // One layer: a back ends the search, the next leaves.
      await tester.tap(back);
      await settle(tester);
      expect(find.byType(ChatSearchField), findsNothing);
      await tester.tap(back);
      await settle(tester);
      expect(chat, findsNothing);
    });

    testWidgets('a press on the message field gives it the keyboard as the '
        'chat lands', (tester) async {
      final read = Completer<ChatDataSource>();
      await pumpList(tester, () => read.future);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      await tester.tap(find.byType(ComposerView));
      await settle(tester);
      expect(tester.testTextInput.isVisible, isFalse);

      read.complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('a channel read alone has no message field, before it is there '
        'or after', (tester) async {
      final channel = BundledAccount.chats.firstWhere(
        (chat) => chat.title == 'Perf notes',
      );
      final read = Completer<ChatDataSource>();
      await pumpList(tester, () => read.future, requested: channel.id);
      await settle(tester);
      expectHeader(tester, channel.title);
      final field = find.descendant(
        of: find.byType(ComposerView),
        matching: find.byType(EditableText),
      );
      expect(find.byType(ComposerView), findsOneWidget);
      expect(field, findsNothing);
      read.complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      expect(field, findsNothing);
    });

    testWidgets('its words are the chrome\'s, and its header is the one the '
        'chat keeps', (tester) async {
      final read = Completer<ChatDataSource>();
      await pumpList(tester, () => read.future);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      expectChromeText(tester);
      final header = find.byType(ChatHeader);
      final before = tester.state(header);
      final place = tester.getRect(header);
      final composer = tester.getRect(find.byType(ComposerView));

      read.complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      expect(tester.state(header), same(before));
      expect(tester.getRect(header), place);
      expect(tester.getRect(find.byType(ComposerView)), composer);
    });

    testWidgets('a preview has the avatar and the title, and no control', (
      tester,
    ) async {
      await pumpList(tester, never);
      final row = tester.getRect(SyncedChatList.row(first.id));
      final press = await tester.startGesture(
        Offset(row.left + 30, row.center.dy),
      );
      await tester.pump(PeekTiming.rowHold);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.byKey(ChatHeader.titleKey), findsOneWidget);
      expect(find.byType(ChatScrollView), findsNothing);
      expect(back, findsNothing);
      expect(search, findsNothing);
      expect(find.byType(ComposerView), findsNothing);
      await press.up();
      await settle(tester);
    });
  });

  testWidgets('a chat that failed keeps its back and its menu, and a burst on '
      'retry reads it once', (tester) async {
    var reads = 0;
    final again = Completer<ChatDataSource>();
    await pumpList(tester, () {
      reads++;
      return reads == 1 ? Future.error(StateError('refused')) : again.future;
    });
    await tester.tap(SyncedChatList.row(first.id));
    await settle(tester);
    expectHeader(tester, first.title);
    expect(search, findsNothing);
    expect(find.byType(ComposerView), findsNothing);
    expectChromeText(tester);
    final retry = find.text(TestL10n.en.actionRetry);
    for (var i = 0; i < 4; i++) {
      await tester.tap(retry);
    }
    await settle(tester);
    expect(reads, 2);
    expectHeader(tester, first.title);
    expect(find.byType(ComposerView), findsOneWidget);

    again.complete(GeneratedChatDataSource(messageCount: 200));
    await settle(tester);
    expect(find.byType(ChatScrollView), findsOneWidget);
  });
}
