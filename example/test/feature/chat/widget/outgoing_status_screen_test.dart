/// The demo chat's own messages as the app draws them: the status in the
/// time pill, the error badge of a failed message and the menu it opens,
/// Retry and Delete, the status semantics and announcements, each control
/// guarded against a burst.
library;

import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/failed_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const chat = ChatId('chat');
  const history = 200;

  late SoftKeyboardPort$Fake keyboard;
  late FakeOutboxTransfers transfers;
  late GeneratedChatDataSource source;

  setUp(() {
    keyboard = SoftKeyboardPort$Fake();
    transfers = FakeOutboxTransfers();
    source = GeneratedChatDataSource(messageCount: history);
  });

  tearDown(() async {
    await keyboard.dispose();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<Dependencies> pumpApp(WidgetTester tester) async {
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(outboxTransfers: transfers),
    ))!;
    addTearDown(dependencies.dispose);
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
    return dependencies;
  }

  Future<void> sendFromComposer(WidgetTester tester, String text) async {
    // The composer's field is a leaf package's type, which a host does not
    // name.
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'ComposerField',
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    tester.testTextInput.enterText(text);
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>(ChatComposerActions.primary)),
    );
    await settle(tester);
  }

  Finder bubbleOf(String text) => find.byWidgetPredicate(
    (widget) => switch (widget) {
      MessageBubble(message: ChatMessage$User(:final content)) =>
        content.contains(text),
      _ => false,
    },
  );

  Finder metaOf(String text) =>
      find.descendant(of: bubbleOf(text), matching: find.byType(MessageMeta));

  Finder badgeOf(String text) =>
      find.descendant(of: bubbleOf(text), matching: find.byType(FailedBadge));

  DeliveryGlyph? deliveryOf(WidgetTester tester, String text) =>
      tester.widget<MessageMeta>(metaOf(text)).delivery;

  Future<void> sendFailed(
    WidgetTester tester,
    Dependencies dependencies,
  ) async {
    LabBackend(
      dependencies.account,
    ).server!.script(chat, ChatServerScript.reject);
    await sendFromComposer(tester, 'not this time');
  }

  testWidgets('the pill shows a clock while sending, one check once sent and '
      'the second only when the server says it was read', (tester) async {
    final semantics = tester.ensureSemantics();
    final dependencies = await pumpApp(tester);
    final outbox = dependencies.account.outbox.chat(chat);

    final message = outbox.sendText('on its way')!;
    await tester.pump();
    expect(deliveryOf(tester, 'on its way'), DeliveryGlyph.sending);
    expect(
      tester.getSemantics(metaOf('on its way')).label,
      contains(TestL10n.en.deliveryStatus('sending')),
    );

    await settle(tester);
    expect(
      dependencies.account.outbox.outbox
          .byClientMessageId(chat, message.clientMessageId)
          ?.status,
      const OutgoingStatus.sent(),
    );
    expect(deliveryOf(tester, 'on its way'), DeliveryGlyph.sent);
    expect(
      tester.getSemantics(metaOf('on its way')).label,
      contains(TestL10n.en.deliveryStatus('sent')),
    );

    LabBackend(dependencies.account).server!.markRead(chat, history);
    await tester.pump();
    expect(deliveryOf(tester, 'on its way'), DeliveryGlyph.read);
    semantics.dispose();
  });

  // What the pill of a message of each kind shows, read from the widget
  // that draws it: the meta of a bubble, the pill of a message without one.
  EmojiSendState markOf(WidgetTester tester, String body) {
    final emoji = find.descendant(
      of: bubbleOf(body),
      matching: find.byType(EmojiMessage),
    );
    if (emoji.evaluate().isNotEmpty) {
      return tester.widget<EmojiMessage>(emoji).sendState ??
          EmojiSendState.read;
    }
    return switch (deliveryOf(tester, body)) {
      DeliveryGlyph.sending => EmojiSendState.sending,
      DeliveryGlyph.sent => EmojiSendState.sent,
      DeliveryGlyph.read => EmojiSendState.read,
      DeliveryGlyph.notSent => EmojiSendState.error,
      null => EmojiSendState.none,
    };
  }

  for (final (kind, body) in [
    ('a text', 'every kind the same'),
    ('an emoji-only message', '😀'),
    ('a sticker', StickerMessageBody.of(StaticStickerPack.stickers.first)),
  ]) {
    testWidgets('$kind shows the clock while sending, one check once sent '
        'and two once read', (tester) async {
      final dependencies = await pumpApp(tester);
      final outbox = dependencies.account.outbox.chat(chat);

      outbox.sendText(body);
      await tester.pump();
      expect(markOf(tester, body), EmojiSendState.sending);

      await settle(tester);
      expect(markOf(tester, body), EmojiSendState.sent);

      LabBackend(dependencies.account).server!.markRead(chat, history);
      await tester.pump();
      expect(markOf(tester, body), EmojiSendState.read);
    });
  }

  testWidgets('a failed message shows the error badge beside its time, '
      'labelled not sent, with a retry action and hint', (tester) async {
    final semantics = tester.ensureSemantics();
    final dependencies = await pumpApp(tester);

    await sendFailed(tester, dependencies);

    expect(badgeOf('not this time'), findsOneWidget);
    expect(deliveryOf(tester, 'not this time'), DeliveryGlyph.notSent);
    expect(
      tester.getSemantics(metaOf('not this time')).label,
      contains(TestL10n.en.deliveryStatus('notSent')),
    );
    final badge = tester.getSemantics(badgeOf('not this time'));
    expect(badge.hint, TestL10n.en.deliveryRetryHint);
    final retry = CustomSemanticsAction(label: TestL10n.en.deliveryRetry);
    expect(
      badge.getSemanticsData().customSemanticsActionIds,
      contains(CustomSemanticsAction.getIdentifier(retry)),
    );

    tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
      badge.id,
      SemanticsAction.customAction,
      CustomSemanticsAction.getIdentifier(retry),
    );
    await settle(tester);

    expect(transfers.retried, hasLength(1));
    semantics.dispose();
  });

  testWidgets('a tap on the badge opens the menu as a menu interaction, with '
      'Retry and Delete, reported once for a burst', (tester) async {
    final dependencies = await pumpApp(tester);
    await sendFailed(tester, dependencies);
    final diagnostics = RecordingDiagnostics.install();

    for (var i = 0; i < 5; i++) {
      await tester.tap(badgeOf('not this time'));
    }
    await settle(tester);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Reply'), findsNothing);
    expect(diagnostics.whereOp(OutgoingRowOp.badgeMenuOpened), [
      isChatEvent(
        level: ChatEventLevel.debug,
        category: ChatEventCategory.outbox,
        correlation: ChatCorrelation(
          chatId: chat,
          clientMessageId: transfers.requests.last.idempotencyKey,
          scrollId: '$history',
        ),
        fields: {'pointer': 'touch'},
      ),
    ]);
    expectChromeText(tester, within: find.text('Retry'));
  });

  testWidgets('a burst of taps on Retry repeats the message once', (
    tester,
  ) async {
    final dependencies = await pumpApp(tester);
    await sendFailed(tester, dependencies);
    await tester.tap(badgeOf('not this time'));
    await settle(tester);

    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('Retry'), warnIfMissed: false);
    }
    await settle(tester);

    expect(transfers.retried, hasLength(1));
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a burst of taps on Delete takes the message away once', (
    tester,
  ) async {
    final dependencies = await pumpApp(tester);
    await sendFailed(tester, dependencies);
    await tester.tap(badgeOf('not this time'));
    await settle(tester);

    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('Delete'), warnIfMissed: false);
    }
    await settle(tester);

    expect(transfers.cancelled, hasLength(1));
    expect(bubbleOf('not this time'), findsNothing);
  });

  testWidgets('on desktop a click on the badge opens nothing; a right click '
      'on the message opens Copy and Delete', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final dependencies = await pumpApp(tester);
    await sendFailed(tester, dependencies);
    final diagnostics = RecordingDiagnostics.install();

    await tester.tap(badgeOf('not this time'), kind: PointerDeviceKind.mouse);
    await settle(tester);
    expect(find.text('Delete'), findsNothing, reason: 'no menu on a click');
    expect(diagnostics.whereOp(OutgoingRowOp.badgeMenuOpened), isEmpty);

    await tester.tap(
      bubbleOf('not this time'),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
      warnIfMissed: false,
    );
    await settle(tester);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('on Android a long press on a failed message opens its menu, '
      'not a selection', (tester) async {
    final dependencies = await pumpApp(tester);
    await sendFailed(tester, dependencies);

    await tester.longPress(bubbleOf('not this time'), warnIfMissed: false);
    await settle(tester);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'ComposerField',
      ),
      findsOneWidget,
      reason: 'no selection bar took the composer',
    );
  });

  testWidgets('on Android a long press on a sent message still selects it', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.longPress(
      find.byType(MessageBubble).last,
      warnIfMissed: false,
    );
    await settle(tester);

    expect(find.text('Retry'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'ComposerField',
      ),
      findsNothing,
      reason: 'the selection bar replaced the composer',
    );
  });

  testWidgets('a send announces its start and its end only', (tester) async {
    final dependencies = await pumpApp(tester);
    tester.takeAnnouncements();

    dependencies.account.outbox.chat(chat).sendText('announced');
    await settle(tester);

    expect(
      [
        for (final announcement in tester.takeAnnouncements())
          announcement.message,
      ],
      [
        TestL10n.en.deliveryStatus('sending'),
        TestL10n.en.deliveryStatus('sent'),
      ],
    );
  });
}
