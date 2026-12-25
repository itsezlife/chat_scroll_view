/// The options of one item of a message the user is sending: its menu is
/// Cancel sending (with Copy above it when the message has text), and the
/// choice drops that one item while the rest send.
///
/// **Seam:** a presented [MessageMenu] over a chat bound to a `AppOutbox`
/// (fake transfers, the fake server), wired as the chat screen wires it
/// (`isSending`, `onCancelSending`), opened from the options part of an
/// item (`MediaHitPart` with `MediaPart.options`); observed through the
/// presented rows, the outbox's transfers and the chat's row.
library;

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart'
    show MediaDimensions, PreparedKind, PreparedMedia;

import '../../../support/test_outbox.dart';

// The options dots are Android's.
final _android = TargetPlatformVariant.only(TargetPlatform.android);

void main() {
  const chat = ChatId('c1');

  late FakeOutboxTransfers transfers;
  late AppOutbox demo;
  late GeneratedChatDataSource source;
  late OutboxChat bound;
  late MessageMenu menu;

  List<MediaItem> mediaOf(int id) => switch (source.getMessage(id)) {
    UserChatMessage(:final media) => media,
    _ => const [],
  };

  setUp(() {
    transfers = FakeOutboxTransfers();
    demo = TestOutbox.over(
      transfers,
      server: DemoChatServer(peerDelay: Duration.zero),
      latency: AccountMessages$Fake.defaultLatency,
    );
    source = GeneratedChatDataSource(messageCount: 3);
  });

  Future<({int id, List<MediaItemId> items})> sendAlbum(
    WidgetTester tester, {
    String body = '',
  }) async {
    bound = demo.chat(chat);
    await tester.runAsync(() => bound.bind(source).restore());
    menu = MessageMenu(
      dataSource: source,
      clipboard: FakeRichClipboard(),
      actions: MessageMenuActions(
        onDelete: (_) {},
        onEdit: (_) {},
        onCancelSending: (id, item) => bound.binding.cancelItemAt(id, item.id),
        onDeleteUnsent: (id) => bound.binding.deleteOutgoingAt(id),
      ),
      delivery: MessageDelivery$Outbox(bound.binding),
      mediaOf: mediaOf,
    );
    final message = bound
        .sendPlanned(
          [
            PlannedSend.group([
              AttachItems.animation('g1'),
              AttachItems.animation('g2'),
            ], form: SendForm.media),
          ],
          bodies: [body],
          // Prepared, so the job waits on their uploads: it sends until the
          // test says otherwise.
          prepared: {
            for (final id in ['g1', 'g2'])
              AttachItemId(id): PreparedMedia(
                kind: PreparedKind.video,
                path: '/$id.mp4',
                isOriginal: false,
                byteSize: 100,
                dimensions: const MediaDimensions(480, 270),
              ),
          },
        )
        .single!;
    await tester.runAsync(pumpEventQueue);
    return (
      id: message.position,
      items: [for (final item in message.items) item.id],
    );
  }

  // The options of [item], or a tap beside the bubble without one.
  Future<void> open(WidgetTester tester, int id, [MediaItemId? item]) async {
    final request = switch (item) {
      final item? => ChatMessageMenuRequest(
        messageId: id,
        slotGlobal: const Rect.fromLTWH(0, 100, 400, 300),
        tapGlobal: const Offset(380, 110),
        inlineHit: ChatInlineHit.bodyPart(
          messageId: id,
          partId: MediaHitPart(item, part: MediaPart.options),
          role: ChatBodyPartRole.menu,
          rect: const Rect.fromLTWH(360, 100, 40, 40),
        ),
      ),
      null => ChatMessageMenuRequest(
        messageId: id,
        slotGlobal: const Rect.fromLTWH(0, 100, 400, 300),
        tapGlobal: const Offset(20, 200),
        pointState: ChatMessageMenuPointState.outside,
      ),
    };
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => menu.present(context, request),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the options of an item of a sending message offer Cancel '
      'sending alone, with no reactions', (tester) async {
    final sent = await sendAlbum(tester);
    await open(tester, sent.id, sent.items.first);

    expect(find.text('Cancel sending'), findsOneWidget);
    for (final other in ['Reply', 'Copy', 'Forward', 'Pin', 'Edit', 'Delete']) {
      expect(find.text(other), findsNothing, reason: other);
    }
    expect(find.text(MessageMenuCatalog.mobileReactions.first), findsNothing);
    await tester.runAsync(demo.dispose);
  }, variant: _android);

  testWidgets('with text, Copy comes above Cancel sending', (tester) async {
    final sent = await sendAlbum(tester, body: 'caption');
    await open(tester, sent.id, sent.items.first);

    final copy = tester.getTopLeft(find.text('Copy'));
    final cancel = tester.getTopLeft(find.text('Cancel sending'));
    expect(copy.dy, lessThan(cancel.dy));
    await tester.runAsync(demo.dispose);
  }, variant: _android);

  testWidgets('Cancel sending drops that one item, and the rest send', (
    tester,
  ) async {
    final sent = await sendAlbum(tester);
    await open(tester, sent.id, sent.items.first);

    await tester.tap(find.text('Cancel sending'));
    await tester.pumpAndSettle();
    await tester.runAsync(pumpEventQueue);

    expect(transfers.removedItems, [
      (transfers.jobs.single.id, '${sent.items.first}'),
    ]);
    expect(transfers.cancelled, isEmpty);
    expect([for (final item in mediaOf(sent.id)) item.id], [sent.items.last]);
    await tester.runAsync(demo.dispose);
  }, variant: _android);

  testWidgets('a tap beside a sending message offers Copy and Cancel '
      'sending alone, with no reactions', (tester) async {
    final sent = await sendAlbum(tester, body: 'caption');
    await open(tester, sent.id);

    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Cancel sending'), findsOneWidget);
    for (final other in ['Reply', 'Forward', 'Pin', 'Edit', 'Delete']) {
      expect(find.text(other), findsNothing, reason: other);
    }
    expect(find.text(MessageMenuCatalog.mobileReactions.first), findsNothing);
    await tester.runAsync(demo.dispose);
  }, variant: _android);

  testWidgets('Cancel sending from beside the bubble cancels the whole '
      'message', (tester) async {
    final sent = await sendAlbum(tester);
    final job = transfers.jobs.single.id;
    await open(tester, sent.id);

    await tester.tap(find.text('Cancel sending'));
    await tester.pumpAndSettle();
    await tester.runAsync(pumpEventQueue);

    expect(transfers.cancelled, [job]);
    expect(transfers.removedItems, isEmpty);
    expect(source.getMessage(sent.id), isNot(isA<UserChatMessage>()));
    await tester.runAsync(demo.dispose);
  }, variant: _android);
}
