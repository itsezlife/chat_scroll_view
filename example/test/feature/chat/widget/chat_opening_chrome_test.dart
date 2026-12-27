import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_search_field.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart'
    show AttachPicker;
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatAvatar, ChatOpeningArea, HeldOpenPolicy;
import 'package:chrome_foundation/chrome_foundation.dart' show PeekTiming;
import 'package:chrome_foundation/testing.dart' show expectChromeText;
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:control/control.dart';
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
  late FakeOutboxTransfers transfers;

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
    AttachPicker? attachPicker,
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
          attachPicker: attachPicker,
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
        outboxTransfers: transfers = FakeOutboxTransfers(),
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

    testWidgets('a burst on search opens it once, and what was looked for is '
        'found as the chat lands', (tester) async {
      final read = Completer<ChatDataSource>();
      await pumpList(tester, () => read.future);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      for (var i = 0; i < 4; i++) {
        await tester.tap(search, warnIfMissed: false);
      }
      await settle(tester);
      final field = find.byType(ChatSearchField);
      expect(field, findsOneWidget);
      await tester.enterText(
        find.descendant(of: field, matching: find.byType(EditableText)),
        'lorem',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);

      read.complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      final controller = tester
          .element(field)
          .controllerOf<ChatSearchController>();
      expect(controller.state, isA<ChatSearchState$Populated>());
      // One layer: a back ends the search, the next leaves.
      await tester.tap(back);
      await settle(tester);
      expect(field, findsNothing);
      await tester.tap(back);
      await settle(tester);
      expect(chat, findsNothing);
    });

    testWidgets('a back ends the search first', (tester) async {
      await pumpList(tester, never);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      await tester.tap(search);
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(ChatSearchField), findsNothing);
      expect(chat, findsOneWidget);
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

  group('the composer while the chat opens', () {
    final field = find.descendant(
      of: find.byType(ComposerView),
      matching: find.byWidgetPredicate(
        (widget) => '${widget.runtimeType}' == 'ExtendedEditableText',
      ),
    );
    Finder button(String id) => find.byKey(ValueKey<String>(id));
    String typed(WidgetTester tester) => tester
        .widget<ComposerView>(find.byType(ComposerView))
        .controller
        .text
        .text;

    // Where the panel stands in the keyboard's place.
    void phone(WidgetTester tester) {
      tester.view
        ..physicalSize = const Size(400, 850)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    // Types as a user does: a press on the field, then the keyboard's text.
    Future<void> type(WidgetTester tester, String text) async {
      await tester.tap(field);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
      tester.testTextInput.enterText(text);
      await tester.pump();
    }

    testWidgets('a burst on the field raises the keyboard at once, and what is '
        'typed stays with it as the chat lands', (tester) async {
      final read = Completer<ChatDataSource>();
      await pumpList(tester, () => read.future);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      for (var i = 0; i < 4; i++) {
        await tester.tap(field);
      }
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
      tester.testTextInput.enterText('half a tho');
      await tester.pump();
      final before = tester.state(field);

      read.complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      expect(find.byType(ChatScrollView), findsOneWidget);
      expect(tester.state(field), same(before));
      expect(typed(tester), 'half a tho');
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
    });

    testWidgets('has the draft on the first frame it is seen in', (
      tester,
    ) async {
      await pumpList(tester, never);
      await dependencies.chat.stores.drafts.write(
        ChatId(first.id.value),
        const ComposerDraft(markdown: 'left here'),
      );
      await tester.tap(SyncedChatList.row(first.id));
      await untilShown(tester);
      expect(typed(tester), 'left here');
      await settle(tester);
    });

    testWidgets('keeps what is typed in a chat left before it lands', (
      tester,
    ) async {
      await pumpList(tester, never);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      await type(tester, 'for later');
      await tester.tap(back);
      await settle(tester);
      expect(
        await dependencies.chat.stores.drafts.read(ChatId(first.id.value)),
        const ComposerDraft(markdown: 'for later'),
      );
    });

    for (final (platform, atOnce) in [
      (TargetPlatform.android, true),
      (TargetPlatform.iOS, true),
      (TargetPlatform.macOS, false),
    ]) {
      testWidgets(
        'a burst on send sends once, its row ${atOnce ? 'there at '
                  'once' : 'there with the chat'}, as ${platform.name} has it',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          final read = Completer<ChatDataSource>();
          await pumpChat(tester, () => read.future);
          await settle(tester);
          await type(tester, 'sent early');
          final send = tester.getCenter(button(ChatComposerActions.primary));
          for (var i = 0; i < 3; i++) {
            await tester.tapAt(send);
          }
          await settle(tester);
          expect(typed(tester), isEmpty);
          expect(transfers.requests, hasLength(1));
          final bubble = find.byType(MessageBubble);
          expect(bubble, atOnce ? findsOneWidget : findsNothing);
          expect(spinner, findsNothing);
          final place = atOnce ? tester.getRect(bubble) : null;

          read.complete(GeneratedChatDataSource(messageCount: 200));
          await settle(tester);
          expect(find.byType(ChatScrollView), findsOneWidget);
          expect(transfers.requests, hasLength(1));
          final landed = find.byWidgetPredicate(
            (widget) =>
                widget is MessageBubble && widget.message.text == 'sent early',
          );
          expect(landed, findsOneWidget);
          if (place != null) expect(tester.getRect(landed), place);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
          debugDefaultTargetPlatformOverride = null;
        },
      );
    }

    testWidgets('its panel opens at once, once for a burst, and stays as the '
        'chat lands', (tester) async {
      phone(tester);
      final read = Completer<ChatDataSource>();
      await pumpList(tester, () => read.future);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      final toggle = button(ChatComposerActions.panel);
      final low = tester.getRect(toggle).top;
      for (var i = 0; i < 3; i++) {
        await tester.tap(toggle, warnIfMissed: false);
      }
      await settle(tester);
      final raised = tester.getRect(toggle).top;
      expect(raised, lessThan(low));

      read.complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      expect(tester.getRect(toggle).top, raised);
      // One layer: a back closes the panel, the next leaves.
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(tester.getRect(toggle).top, low);
      expect(chat, findsOneWidget);
    });

    testWidgets('a back closes its panel first', (tester) async {
      phone(tester);
      await pumpList(tester, never);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      final toggle = button(ChatComposerActions.panel);
      final low = tester.getRect(toggle).top;
      await tester.tap(toggle);
      await settle(tester);
      expect(tester.getRect(toggle).top, lessThan(low));
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(tester.getRect(toggle).top, low);
      expect(chat, findsOneWidget);
    });

    testWidgets('a burst on attach opens the picker once, there still as the '
        'chat lands', (tester) async {
      final read = Completer<ChatDataSource>();
      final picked = Completer<AttachOutcome>();
      final pickers = <BuildContext>[];
      await pumpList(
        tester,
        () => read.future,
        attachPicker: (context) {
          pickers.add(context);
          return picked.future;
        },
      );
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      final attach = tester.getCenter(button(ChatComposerActions.attach));
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(attach);
      }
      await settle(tester);
      expect(pickers, hasLength(1));

      read.complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      expect(find.byType(ChatScrollView), findsOneWidget);
      expect(pickers.single.mounted, isTrue);
      await tester.tapAt(attach);
      await settle(tester);
      expect(pickers, hasLength(1));
      picked.complete(const AttachOutcome.cancelled());
      await settle(tester);
    });

    testWidgets('keeps its text over a chat that fails and is opened again', (
      tester,
    ) async {
      final reads = [Completer<ChatDataSource>(), Completer<ChatDataSource>()];
      var at = 0;
      await pumpList(tester, () => reads[at++].future);
      await tester.tap(SyncedChatList.row(first.id));
      await settle(tester);
      await type(tester, 'still mine');
      reads[0].completeError(StateError('refused'));
      await settle(tester);
      expect(find.byType(ComposerView), findsNothing);
      await tester.tap(find.text(TestL10n.en.actionRetry));
      await settle(tester);
      expect(typed(tester), 'still mine');
      reads[1].complete(GeneratedChatDataSource(messageCount: 200));
      await settle(tester);
      expect(typed(tester), 'still mine');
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
