/// Many media picked at once go as several albums, and the chat shows them
/// as its platform does: every message's row is there within a frame of
/// the send (the items are prepared inside their publish jobs, behind the
/// rows), each row slides in at the bottom one after another, and the list
/// stays on its newest message throughout, with no page-down button.
///
/// **Seam:** the app's chat screen over a generated history, the attach
/// flow fed by a picker standing in for the sheet ([ChatAttach.picker]),
/// the demo outbox over a fake transfer engine and a fake device library
/// whose originals are slow; observed through the rows built, the outbox's
/// requests, the list's controller, the page-down button and
/// `RecordingDiagnostics`.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/main.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/scroll_to_bottom_button.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const history = 40;

  for (final (count, albums) in [
    (25, [10, 10, 5]),
    (57, [10, 10, 10, 10, 10, 7]),
  ]) {
    testWidgets('$count items picked at once appear as ${albums.length} '
        'albums at once, each sliding in at the bottom in order, the list '
        'kept on its newest message', (tester) async {
      final diagnostics = RecordingDiagnostics.install();
      final keyboard = FakeSoftKeyboard();
      addTearDown(keyboard.dispose);
      final transfers = FakeOutboxTransfers();
      final source = GeneratedChatDataSource(messageCount: history);
      // Originals take a second each to be lent, as a phone's copies do: a
      // send that read them first would show nothing for many seconds.
      final library = FakeMediaLibrary(
        assets: count,
        originalDelay: const Duration(seconds: 1),
      );
      final services = (await tester.runAsync(
        () => createTestServices(
          outboxTransfers: transfers,
          mediaLibrary: library,
        ),
      ))!;
      addTearDown(services.dispose);
      final picked = Completer<AttachOutcome>();
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChatDemoApp(
          services: services,
          softKeyboard: keyboard,
          chatDataSourceLoader: () async => source,
          attachPicker: (context) => picked.future,
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final controller = tester
          .widget<ChatScrollView>(find.byType(ChatScrollView))
          .controller;
      expect(controller.isAtTail.value, isTrue, reason: 'opened at the tail');

      await tester.tap(
        find.byKey(const ValueKey<String>(ChatComposerActions.attach)),
      );
      await tester.pump();
      diagnostics.clear();
      picked.complete(
        AttachOutcome.send(
          SendRequest(
            items: [
              for (var i = 0; i < count; i++)
                i % 4 == 3
                    ? AttachItems.video(FakeMediaLibrary.assetAt(i).id.value)
                    : AttachItems.photo(FakeMediaLibrary.assetAt(i).id.value),
            ],
            caption: RichText.empty,
          ),
        ),
      );

      // Within a frame of the send: every message accepted, its items to
      // be prepared in their jobs, and the first row built.
      await tester.pump();
      expect(transfers.requests, hasLength(albums.length));
      expect([
        for (final request in transfers.requests) request.items.length,
      ], albums);
      for (final request in transfers.requests) {
        for (final item in request.items) {
          expect(item.source, isA<PublishSource$Prepare>());
        }
      }
      final ids = [for (var i = 0; i < albums.length; i++) history + i];
      expect(rowBuilt(ids.first), findsOneWidget);

      // The rows come in, the list on its newest message all the while.
      final pageDown = <Duration>[];
      final offTail = <Duration>[];
      var elapsed = Duration.zero;
      const frame = Duration(milliseconds: 16);
      while (elapsed < const Duration(seconds: 2)) {
        await tester.pump(frame);
        elapsed += frame;
        if (!controller.isAtTail.value) offTail.add(elapsed);
        if (find.byKey(chatScrollToBottomVisibleKey).evaluate().isNotEmpty) {
          pageDown.add(elapsed);
        }
      }
      expect(offTail, isEmpty, reason: 'the list left its newest message');
      expect(pageDown, isEmpty, reason: 'the page-down button showed');
      expect(controller.anchorMessageId, ids.last);
      final appeared = diagnostics.whereOp(OutboxOp.rowAppeared);
      expect(
        {for (final event in appeared) event.correlation.scrollId},
        {for (final id in ids) '$id'},
        reason: 'every row appears',
      );

      // The previews read the slow originals one after another: the app
      // goes, and they finish.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
  }
}

Finder rowBuilt(int id) => find.byWidgetPredicate(
  (widget) => widget is DemoMessageBubble && widget.message.id == id,
);
