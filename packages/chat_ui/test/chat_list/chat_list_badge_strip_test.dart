import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

void main() {
  const style = ChatListCellStyle.$Android;
  final tokens = ChatListTokens.android;

  Widget row(
    ChatSummary summary, {
    bool saved = false,
    ChatDeliveryMark? mark,
  }) => chatListHost(
    ChatListRowCell(
      row: ChatListRow.of(summary, delivery: mark),
      now: chatListNow,
      saved: saved,
    ),
    height: 120,
  );

  Finder icon(ChromeIconId id) => find.byWidgetPredicate(
    (widget) => widget is ChromeIcon && widget.id == id,
  );

  ChatSummary reacted({int unread = 3, int mentions = 1, bool muted = false}) =>
      chat(
        1,
        unread: unread,
        mentions: mentions,
        muted: muted,
      ).copyWith(unreadReactions: 2);

  testWidgets('order from the end: the count, the @, the heart, each the '
      'next gap on', (tester) async {
    await tester.pumpWidget(row(reacted()));
    final count = tester.getRect(find.byType(ChromeCounterBadge));
    final at = tester.getRect(icon(ChromeIconId.mention));
    // The heart's glyph is 24, centred on its 20.666 square.
    final heart = tester.getRect(icon(ChromeIconId.reaction));
    expect(count.right, closeTo(400 - style.badgeEndInset, 0.01));
    expect(at.width, closeTo(style.badgeHeight, 0.01));
    expect(at.right, closeTo(count.left - style.badgeGap, 0.01));
    expect(heart.width, 24);
    expect(
      heart.center.dx,
      closeTo(at.left - style.badgeGap - style.badgeHeight / 2, 0.01),
    );
    expect(heart.center.dy, closeTo(count.center.dy, 0.01));
    expectChromeText(tester, within: find.byType(ChatListRowCell));
  });

  testWidgets('the heart is red, grey in a muted chat; the @ stays blue', (
    tester,
  ) async {
    await tester.pumpWidget(row(reacted()));
    expect(
      tester.widget<ChromeIcon>(icon(ChromeIconId.reaction)).color,
      tokens.reaction,
    );
    await tester.pumpWidget(row(reacted(muted: true)));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChromeIcon>(icon(ChromeIconId.reaction)).color,
      tokens.reactionMuted,
    );
    expect(
      tester.widget<ChromeIcon>(icon(ChromeIconId.mention)).color,
      tokens.badge,
    );
  });

  testWidgets('no heart on the saved chat or a failed row', (tester) async {
    await tester.pumpWidget(row(reacted(), saved: true));
    expect(icon(ChromeIconId.reaction), findsNothing);
    await tester.pumpWidget(
      row(
        chat(2, outgoing: true).copyWith(unreadReactions: 1),
        mark: ChatDeliveryMark.failed,
      ),
    );
    await tester.pumpAndSettle();
    expect(icon(ChromeIconId.reaction), findsNothing);
  });

  testWidgets('the heart scales in, then out keeping its room until gone', (
    tester,
  ) async {
    final plain = chat(1, unread: 1);
    await tester.pumpWidget(row(plain));
    expect(icon(ChromeIconId.reaction), findsNothing);
    final count = tester.getRect(find.byType(ChromeCounterBadge));

    await tester.pumpWidget(row(plain.copyWith(unreadReactions: 1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final growing = tester.getRect(icon(ChromeIconId.reaction));
    // The heart's square takes its room at once; the glyph grows in it.
    expect(
      tester.getRect(find.byType(ChromeCounterBadge)),
      count,
      reason: 'the count keeps its place at the end',
    );
    await tester.pumpAndSettle();
    final settled = tester.getRect(icon(ChromeIconId.reaction));
    expect(growing.center, settled.center);

    await tester.pumpWidget(row(plain));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(icon(ChromeIconId.reaction), findsOneWidget);
    await tester.pumpAndSettle();
    expect(icon(ChromeIconId.reaction), findsNothing);
  });

  testWidgets("the count rolls in its own chat's row, and shows at once in a "
      'row built for another chat', (tester) async {
    await tester.pumpWidget(row(chat(1, unread: 3)));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(row(chat(1, unread: 4)));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();

    await tester.pumpWidget(row(chat(2, unread: 12)));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('the last badge going keeps the strip until it has scaled '
      'out, then the preview takes the room', (tester) async {
    final long = 'a line long enough to run past ' * 4;
    await tester.pumpWidget(row(chat(1, unread: 3, preview: long)));
    await tester.pump(const Duration(milliseconds: 200));
    final cut = tester.getSize(find.byType(ChatListPreviewText)).width;
    final pill = tester.getRect(find.byType(ChromeCounterBadge));
    await tester.pumpWidget(row(chat(1, preview: long)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getRect(find.byType(ChromeCounterBadge)), pill);
    expect(tester.getSize(find.byType(ChatListPreviewText)).width, cut);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(ChatListPreviewText)).width,
      greaterThan(cut),
    );
  });

  testWidgets('assistive technology reads the unread reactions', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(row(reacted()));
    expect(
      find.bySemanticsLabel(
        RegExp(ChromeStringsPresets.english.chatList.reacted),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });
}
