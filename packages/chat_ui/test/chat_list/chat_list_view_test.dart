import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_md/flutter_md.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

void main() {
  final strings = ChromeStringsPresets.english;

  Future<ChatListRig> pumpList(
    WidgetTester tester, {
    List<ChatSummary> cached = const [],
    List<ChatSummary> server = const [],
    int pageSize = 100,
    OpenLog? log,
    VoidCallback? onOpenArchive,
    ChatListCellBuilder? cellBuilder,
    ChatDeliveryOf? deliveryOf,
    ChatAvatarBuilder? avatarBuilder,
    double width = 400,
    double textScale = 1,
    ChromeStrings? chromeStrings,
    bool unreachable = false,
    EdgeInsets padding = EdgeInsets.zero,
    ValueChanged<double>? onScrolled,
    DateTime Function()? now,
  }) async {
    final rig = await ChatListRig.create(
      cached: cached,
      server: server,
      pageSize: pageSize,
      onOpen: (log ?? OpenLog()).open,
      onOpenArchive: onOpenArchive,
    );
    addTearDown(rig.dispose);
    rig.source.unreachable = unreachable;
    unawaited(rig.data.load());
    await tester.pumpWidget(
      chatListHost(
        ChatListView(
          dataSource: rig.data,
          controller: rig.controller,
          cellBuilder: cellBuilder,
          deliveryOf: deliveryOf,
          avatarBuilder: avatarBuilder,
          now: now ?? () => chatListNow,
          padding: padding,
          onScrolled: onScrolled,
        ),
        width: width,
        textScale: textScale,
        strings: chromeStrings,
      ),
    );
    await tester.pump();
    return rig;
  }

  // Every row mark is a stock chrome icon: one glyph of one fill.
  Finder mark(ChromeIconId id) => find.byWidgetPredicate(
    (widget) => widget is ChromeIcon && widget.id == id,
  );

  // A pill reading [text]: the failed mark's, or the count's ("" a dot).
  Finder badge(String text) => find.byWidgetPredicate(
    (widget) => switch (widget) {
      ChatListBadge(text: final t) => t == text,
      ChromeCounterBadge(:final count, :final dot) =>
        ChromeCounterRoll.textOf(count, dot: dot) == text,
      _ => false,
    },
  );

  Color fillOf(WidgetTester tester, String text) =>
      switch (tester.widget(badge(text))) {
        ChatListBadge(:final fill) || ChromeCounterBadge(:final fill) => fill,
        final other => throw StateError('no badge: $other'),
      };

  Finder rowOf(int n) => find.byKey(ValueKey<Object>(chatId(n)));

  group('what stays for some seconds once opened', () {
    // A photo opened for ten seconds, four of them gone.
    ChatSummary counting() => chat(
      1,
      kind: ChatKind.group,
      content: MessagePreview(
        kind: MessagePreviewKind.photo,
        viewOnce: true,
        staysFor: const Duration(seconds: 10),
        goesAt: chatListNow.add(const Duration(seconds: 6)),
      ),
    );

    testWidgets('its line turns at the end of its time by itself', (
      tester,
    ) async {
      var now = chatListNow;
      await pumpList(tester, width: 600, cached: [counting()], now: () => now);
      expect(previewText('Ann: Self-destructing photo'), findsOneWidget);
      now = now.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      expect(previewText('Ann: Self-destructing photo'), findsOneWidget);
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(previewText('Photo has expired'), findsOneWidget);
    });

    testWidgets('a list opened after its time reads it as gone', (
      tester,
    ) async {
      await pumpList(
        tester,
        cached: [counting()],
        now: () => chatListNow.add(const Duration(minutes: 1)),
      );
      expect(previewText('Photo has expired'), findsOneWidget);
    });

    testWidgets('a list closed before its time leaves no timer', (
      tester,
    ) async {
      await pumpList(tester, cached: [counting()]);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('a recording to be opened once', () {
    List<ChatSummary> recordings() => [
      for (final (n, kind) in const [
        (1, MessagePreviewKind.voice),
        (2, MessagePreviewKind.roundVideo),
      ])
        chat(
          n,
          ago: n,
          content: MessagePreview(kind: kind, viewOnce: true),
        ),
    ];

    for (final MapEntry(key: platform, value: words)
        in const <TargetPlatform, List<String>>{
          TargetPlatform.android: [
            'One-time voice message',
            'One-time video message',
          ],
          TargetPlatform.iOS: ['Voice message', 'Video message'],
          TargetPlatform.macOS: [
            'One-time voice message',
            'One-time video message',
          ],
        }.entries) {
      testWidgets(
        'is named by the words of ${platform.name}',
        (tester) async {
          await pumpList(tester, width: 600, cached: recordings());
          for (final text in words) {
            expect(previewText(text), findsOneWidget);
          }
        },
        variant: TargetPlatformVariant.only(platform),
      );
    }
  });

  group('row variants', () {
    testWidgets('a direct chat: title, preview, time, no prefix', (
      tester,
    ) async {
      await pumpList(tester, cached: [chat(1, preview: 'see you', ago: 5)]);
      expect(find.text('Chat 1'), findsOneWidget);
      expect(previewText('see you'), findsOneWidget);
      expect(find.text('11:55'), findsOneWidget);
      expect(find.text('CC', findRichText: true), findsNothing);
      expectChromeText(tester, within: find.byType(ChatListView));
    });

    testWidgets('a long title takes the room up to the date', (tester) async {
      await pumpList(
        tester,
        cached: [chat(1, title: 'A title long enough to run past any row')],
      );
      final title = find.text('A title long enough to run past any row');
      final date = find.text('11:59');
      final gap = tester.getTopLeft(date).dx - tester.getTopRight(title).dx;
      expect(gap, inInclusiveRange(7, 8));
    });

    testWidgets('a group: the sender before the text, You for the user', (
      tester,
    ) async {
      await pumpList(
        tester,
        cached: [
          chat(1, kind: ChatKind.group, sender: 'Bob', preview: 'hi'),
          chat(2, kind: ChatKind.group, outgoing: true, preview: 'yo', ago: 2),
        ],
      );
      expect(previewText('Bob: hi'), findsOneWidget);
      expect(previewText('You: yo'), findsOneWidget);
    });

    testWidgets('a draft reads Draft: in the draft colour', (tester) async {
      await pumpList(
        tester,
        cached: [
          chat(
            1,
            draft: ChatDraft(
              text: const RichText.plain('half a thought'),
              date: minutesAgo(0),
            ),
          ),
        ],
      );
      final preview = previewText('Draft: half a thought');
      expect(preview, findsOneWidget);
      final widget = tester.widget<MarkdownWidget>(preview);
      final paragraph = widget.markdown.blocks.single as MD$Paragraph;
      // The prefix is a span of its own, in the theme's prefix colour.
      expect(paragraph.spans.first.text, 'Draft: ');
      expect(paragraph.spans.first.style, MD$Style.mention);
      expect(widget.theme!.mentionColor, ChatListTokens.android.draft);
    });

    testWidgets('delivery marks: sent, read, and the host clock', (
      tester,
    ) async {
      await pumpList(
        tester,
        cached: [
          chat(1, outgoing: true, topId: 5, readOutbox: 4),
          chat(2, outgoing: true, topId: 5, readOutbox: 5, ago: 2),
          chat(3, outgoing: true, ago: 3),
        ],
        deliveryOf: (summary) =>
            summary.chat == chatId(3) ? ChatDeliveryMark.sending : null,
      );
      expect(mark(ChromeIconId.sent), findsOneWidget);
      expect(mark(ChromeIconId.read), findsOneWidget);
      expect(mark(ChromeIconId.sending), findsOneWidget);
    });

    testWidgets('badges: count in accent, muted grey, mention, dot, failed', (
      tester,
    ) async {
      await pumpList(
        tester,
        cached: [
          chat(1, unread: 3),
          chat(2, unread: 7, muted: true, ago: 2),
          chat(3, unread: 1, mentions: 1, ago: 3),
          chat(4, markedUnread: true, ago: 4),
          chat(5, outgoing: true, ago: 5),
        ],
        deliveryOf: (summary) =>
            summary.chat == chatId(5) ? ChatDeliveryMark.failed : null,
      );
      final tokens = ChatListTokens.android;
      expect(fillOf(tester, '3'), tokens.badge);
      expect(fillOf(tester, '7'), tokens.badgeMuted);
      expect(mark(ChromeIconId.mention), findsOneWidget);
      expect(
        tester.widget<ChromeIcon>(mark(ChromeIconId.mention)).color,
        tokens.badge,
      );
      expect(badge(''), findsOneWidget);
      expect(fillOf(tester, '!'), tokens.failed);
      expect(mark(ChromeIconId.muted), findsOneWidget);
    });

    testWidgets('a pinned chat marks its date with the pin', (tester) async {
      await pumpList(tester, cached: [chat(1, pinned: 0), chat(2, ago: 2)]);
      expect(mark(ChromeIconId.pinned), findsOneWidget);
      expect(
        find.descendant(of: rowOf(1), matching: mark(ChromeIconId.pinned)),
        findsOneWidget,
      );
    });

    testWidgets('the row reads as one button to assistive technology', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpList(
        tester,
        cached: [chat(1, unread: 2, muted: true, preview: 'hey')],
      );
      expect(
        find.bySemanticsLabel('Chat 1, Muted, hey, 11:59, 2 unread messages'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('Russian strings', (tester) async {
      await pumpList(
        tester,
        cached: [
          chat(
            1,
            kind: ChatKind.group,
            outgoing: true,
            preview: 'привет',
            ago: 60 * 24 * 2,
          ),
        ],
        chromeStrings: ChromeStringsPresets.russian,
      );
      expect(previewText('Вы: привет'), findsOneWidget);
      expect(find.text('пн'), findsOneWidget);
    });
  });

  group('order', () {
    testWidgets('a new message slides its row to the top', (tester) async {
      final rig = await pumpList(
        tester,
        server: [chat(1, ago: 1), chat(2, ago: 2), chat(3, ago: 3)],
      );
      rig.engine.launched();
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(find.text('Chat 1')).dy;
      final third = tester.getTopLeft(find.text('Chat 3')).dy;

      rig.source.append([
        SyncUpdate.newMessage(
          chatId(3),
          message(30),
          preview: MessagePreview.text('up'),
        ),
      ]);
      await tester.pump();
      await tester.pump();
      // Still where it was as the motion starts, then on its way up.
      expect(tester.getTopLeft(find.text('Chat 3')).dy, closeTo(third, 0.5));
      await tester.pump(const Duration(milliseconds: 60));
      final moving = tester.getTopLeft(find.text('Chat 3')).dy;
      expect(moving, lessThan(third));
      expect(moving, greaterThan(top));

      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Chat 3')).dy, closeTo(top, 0.5));
      expect(rig.order.first, chatId(3));
    });

    testWidgets('a removed row stays under the rows sliding over it', (
      tester,
    ) async {
      final rig = await pumpList(
        tester,
        server: [chat(1, ago: 1), chat(2, ago: 2), chat(3, ago: 3)],
      );
      rig.engine.launched();
      await tester.pumpAndSettle();

      rig.source.append([SyncUpdate.chatRemoved(chatId(2))]);
      await tester.pump();
      await tester.pump();
      expect(find.text('Chat 2'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Chat 2'), findsNothing);
    });
  });

  group('folders', () {
    testWidgets(
      'the archive row counts unread chats; a folder switch shows it',
      (tester) async {
        var archiveOpens = 0;
        final rig = await pumpList(
          tester,
          cached: [
            chat(1),
            chat(2, title: 'Old news', folder: ChatFolder.archive, unread: 4),
            chat(3, title: 'Quiet', folder: ChatFolder.archive, ago: 9),
          ],
          onOpenArchive: () => archiveOpens++,
        );
        expect(find.text(strings.chatList.archivedChats), findsOneWidget);
        expect(
          find.text('Old news, Quiet', findRichText: true),
          findsOneWidget,
        );
        expect(fillOf(tester, '1'), ChatListTokens.android.badgeMuted);
        expect(find.text('Chat 1'), findsOneWidget);

        await tester.tap(find.text(strings.chatList.archivedChats));
        await tester.pump();
        expect(archiveOpens, 1);

        rig.controller.showFolder(ChatFolder.archive);
        await tester.pump();
        expect(find.text('Chat 1'), findsNothing);
        expect(find.text(strings.chatList.archivedChats), findsNothing);
        expect(find.text('Old news'), findsOneWidget);
        expect(find.text('Quiet'), findsOneWidget);
      },
    );

    testWidgets('without an archive opener there is no archive row', (
      tester,
    ) async {
      await pumpList(
        tester,
        cached: [
          chat(1),
          chat(2, folder: ChatFolder.archive),
        ],
      );
      expect(find.text(strings.chatList.archivedChats), findsNothing);
    });
  });

  testWidgets('the padding keeps room above the first row, which scrolls '
      'under it', (tester) async {
    await pumpList(
      tester,
      cached: [for (var n = 1; n <= 30; n++) chat(n, ago: n)],
      padding: const EdgeInsets.only(top: 56, bottom: 20),
    );
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(rowOf(1)).dy, 56);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(rowOf(1)).dy, lessThan(56));
  });

  testWidgets('the list reports how far its rows are scrolled past the top, '
      'never below 0', (tester) async {
    final heard = <double>[];
    await pumpList(
      tester,
      cached: [for (var n = 1; n <= 30; n++) chat(n, ago: n)],
      padding: const EdgeInsets.only(top: 56),
      onScrolled: heard.add,
    );
    await tester.pumpAndSettle();
    expect(heard, [0], reason: 'after the first layout');

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(heard.last, greaterThan(0));
    expect(heard.last, 56 - tester.getTopLeft(rowOf(1)).dy);

    // Pulled past the top: still 0, heard once.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(heard.last, 0);
    expect(heard.where((v) => v < 0), isEmpty);
  });

  group('paging', () {
    testWidgets('the end coming near asks the next page', (tester) async {
      final rig = await pumpList(
        tester,
        server: [for (var n = 1; n <= 60; n++) chat(n, ago: n)],
        pageSize: 15,
      );
      await tester.pumpAndSettle();
      // The first page and as many as fill the screen with rows to spare.
      final first = rig.order.length;
      expect(first, inInclusiveRange(15, 45));

      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
        await tester.pumpAndSettle();
      }
      expect(rig.order, hasLength(60));
      expect(rig.data.hasMore, isFalse);
    });

    testWidgets('a failed page shows the retry row, which asks again', (
      tester,
    ) async {
      final rig = await pumpList(
        tester,
        server: [for (var n = 1; n <= 4; n++) chat(n, ago: n)],
        unreachable: true,
      );
      await tester.pumpAndSettle();
      expect(rig.data.paging, isA<ChatListPaging$Failed>());
      final retry = find.text(
        '${strings.chatList.loadMoreFailed}. ${strings.chatList.retry}',
        findRichText: true,
      );
      expect(retry, findsOneWidget);
      expectChromeText(tester, within: find.byType(ChatListView));

      rig.source.unreachable = false;
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(rig.order, hasLength(4));
      expect(retry, findsNothing);
    });
  });

  group('selection and scrolling', () {
    testWidgets('a long press selects with the check; a tap then toggles', (
      tester,
    ) async {
      final log = OpenLog();
      final rig = await pumpList(
        tester,
        cached: [chat(1), chat(2, ago: 2)],
        log: log,
      );
      await tester.longPress(find.text('Chat 1'));
      await tester.pumpAndSettle();
      expect(rig.controller.selected, {chatId(1)});
      expect(find.byType(ChatListSelectedCheck), findsNWidgets(2));
      await tester.tap(find.text('Chat 2'));
      await tester.pump();
      expect(rig.controller.selected, {chatId(1), chatId(2)});
      expect(log.opened, isEmpty);
    });

    testWidgets('the list reports moving while dragged, and keeps its '
        'offset for the next view', (tester) async {
      final rig = await pumpList(
        tester,
        cached: [for (var i = 0; i < 40; i++) chat(i, ago: i + 1)],
      );
      final moving = <bool>[];
      rig.controller.addScrollingListener(moving.add);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ChatListView)),
      );
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -30));
        await tester.pump();
      }
      expect(rig.controller.scrolling, isTrue);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      expect(position.pixels, greaterThan(0), reason: 'dragged');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(moving, [true, false]);
      expect(rig.order, hasLength(40));
      expect(rig.controller.offset, greaterThan(0));
    });
  });

  group('taps', () {
    testWidgets('a burst of taps opens one chat while it opens', (
      tester,
    ) async {
      final log = OpenLog()..hold = true;
      await pumpList(tester, cached: [chat(1), chat(2, ago: 2)], log: log);
      await tester.tap(find.text('Chat 1'));
      await tester.tap(find.text('Chat 1'));
      await tester.tap(find.text('Chat 2'));
      await tester.pump();
      expect(log.opened, [chatId(1)]);

      log.running!.complete();
      await tester.pump();
      await tester.tap(find.text('Chat 2'));
      await tester.pump();
      expect(log.opened, [chatId(1), chatId(2)]);
    });

    testWidgets("a row presses with the platform's ink in the pressed token, "
        'under its content', (tester) async {
      await pumpList(tester, cached: [chat(1)]);
      final ink = tester.widget<ChromeInk>(
        find.ancestor(
          of: find.text('Chat 1'),
          matching: find.byType(ChromeInk),
        ),
      );
      final tokens = ChromeThemeScope.chatListOf(
        tester.element(find.text('Chat 1')),
      );
      expect(ink.color, tokens.pressed);
      expect(ink.behindChild, isTrue);
      expect(ink.onTap, isNotNull);
    });
  });

  group('fit', () {
    testWidgets('no overflow at 320 wide with text at 2x', (tester) async {
      await pumpList(
        tester,
        width: 320,
        textScale: 2,
        cached: [
          chat(
            1,
            title: 'A chat with a very long title that never fits',
            kind: ChatKind.group,
            sender: 'Somebody with a long name',
            preview: 'and a long preview that runs past the edge',
            unread: 1234,
            mentions: 1,
            pinned: 0,
            muted: true,
          ),
          chat(2, outgoing: true, readOutbox: 99, ago: 60 * 24 * 400),
        ],
      );
      expect(tester.takeException(), isNull);
      final extent = tester.getSize(rowOf(1)).height;
      expect(extent, greaterThan(71));
    });
  });

  group('files dragged over the rows', () {
    testWidgets('the row at a position, as the list is scrolled; none under '
        'the header, on the archive row and past the rows', (tester) async {
      final rig = await pumpList(
        tester,
        cached: [
          for (var n = 1; n <= 3; n++) chat(n, ago: n),
          chat(9, folder: ChatFolder.archive),
        ],
        onOpenArchive: () {},
        padding: const EdgeInsets.only(top: 56),
      );
      rig.controller.pinArchive();
      await tester.pumpAndSettle();
      final list = rig.controller;
      for (final n in [1, 2, 3]) {
        final row = tester.getRect(rowOf(n));
        expect(list.chatAt(row.topLeft + const Offset(1, 1)), chatId(n));
        expect(list.chatAt(row.bottomLeft - const Offset(0, 1)), chatId(n));
      }
      expect(list.chatAt(const Offset(10, 60)), null, reason: 'the archive');
      expect(list.chatAt(const Offset(10, 20)), null, reason: 'the header');
      expect(list.chatAt(const Offset(10, 600)), null, reason: 'no row');

      final second = tester.getCenter(rowOf(2));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -40));
      await tester.pumpAndSettle();
      expect(list.chatAt(tester.getCenter(rowOf(2))), chatId(2));
      expect(tester.getCenter(rowOf(2)), isNot(second));

      await tester.pumpWidget(const SizedBox());
      expect(list.chatAt(second), null, reason: 'no list');
    });

    testWidgets('the named row alone is lit at once, in the token', (
      tester,
    ) async {
      final rig = await pumpList(tester, cached: [chat(1), chat(2, ago: 2)]);
      final tokens = ChromeThemeScope.chatListOf(tester.element(rowOf(1)));
      Color fill(int n) => tester
          .widget<ColoredBox>(
            find
                .descendant(of: rowOf(n), matching: find.byType(ColoredBox))
                .first,
          )
          .color;
      final lit = Color.alphaBlend(tokens.dropTarget, tokens.background);
      rig.controller.lightDropTarget(chatId(1));
      await tester.pump();
      expect((fill(1), fill(2)), (lit, tokens.background));
      rig.controller.lightDropTarget(chatId(2));
      await tester.pump();
      expect((fill(1), fill(2)), (tokens.background, lit));
      rig.controller.lightDropTarget(null);
      await tester.pump();
      expect((fill(1), fill(2)), (tokens.background, tokens.background));
    });
  });

  testWidgets('a host builds its own row over the default one', (tester) async {
    final picked = <CachedChatId>{chatId(2)};
    final log = OpenLog();
    await pumpList(
      tester,
      log: log,
      cached: [chat(1), chat(2, ago: 2)],
      avatarBuilder: (context, chat, version, placeholder) =>
          KeyedSubtree(key: ValueKey('avatar $chat'), child: placeholder),
      cellBuilder: (context, row, onTap, cell) => Stack(
        children: [
          cell,
          if (picked.contains(row.summary.chat))
            const Positioned(right: 8, top: 8, child: Text('picked')),
        ],
      ),
    );
    expect(find.text('picked'), findsOneWidget);
    expect(find.byKey(ValueKey('avatar ${chatId(1)}')), findsOneWidget);
    await tester.tap(find.text('Chat 2'));
    await tester.pump();
    expect(log.opened, [chatId(2)]);
  });
}
