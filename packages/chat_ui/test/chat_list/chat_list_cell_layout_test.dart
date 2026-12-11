import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_md/flutter_md.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

void main() {
  // Each badge a row can show, from a chat without any.
  final badges =
      <
        ({
          String name,
          ChatSummary Function(ChatSummary chat) apply,
          ChatDeliveryMark? delivery,
        })
      >[
        (name: 'none', apply: (chat) => chat, delivery: null),
        (
          name: 'the dot',
          apply: (chat) => chat.copyWith(markedUnread: true),
          delivery: null,
        ),
        (
          name: 'a count',
          apply: (chat) => chat.copyWith(unreadCount: 128),
          delivery: null,
        ),
        (
          name: 'the mention',
          apply: (chat) => chat.copyWith(unreadCount: 2, unreadMentions: 1),
          delivery: null,
        ),
        (
          name: 'the reaction heart',
          apply: (chat) => chat.copyWith(unreadCount: 2, unreadReactions: 1),
          delivery: null,
        ),
        (
          name: 'the failed mark',
          apply: (chat) => chat,
          delivery: ChatDeliveryMark.failed,
        ),
      ];

  final contents = <({String name, ChatSummary chat})>[
    (name: 'words', chat: chat(1, preview: 'hello there')),
    (
      name: 'a thumb and a caption',
      chat: chat(
        1,
        content: MessagePreview(
          kind: MessagePreviewKind.photo,
          text: const RichText.plain('at noon'),
          thumbs: [
            MessagePreviewThumb.of(
              const ContentDescriptor(
                key: ContentKey.document('photo:1'),
                mediaForm: MediaForm.still,
              ),
            ),
          ],
        ),
      ),
    ),
  ];

  // Where the preview's words start, and how tall their line is: the first
  // glyph's x and its baseline follow from them, the words being the same.
  Future<(Offset, double, Offset)> previewOf(
    WidgetTester tester,
    ChatSummary summary,
    ChatDeliveryMark? delivery,
    double textScale,
  ) async {
    await tester.pumpWidget(
      chatListHost(
        ChatListRowCell(
          row: ChatListRow.of(summary, delivery: delivery),
          now: chatListNow,
        ),
        height: 120,
        textScale: textScale,
      ),
    );
    final words = find.descendant(
      of: find.byType(ChatListPreviewText),
      matching: find.byType(MarkdownWidget),
    );
    return (
      tester.getTopLeft(words),
      tester.getSize(words).height,
      tester.getTopLeft(find.byType(ChatListPreviewText)),
    );
  }

  for (final scale in [1.0, 1.3]) {
    for (final content in contents) {
      testWidgets('the preview of ${content.name} keeps its start and '
          'baseline under every badge, at a text scale of $scale', (
        tester,
      ) async {
        final plain = await previewOf(tester, content.chat, null, scale);
        for (final badge in badges.skip(1)) {
          final marked = await previewOf(
            tester,
            badge.apply(content.chat),
            badge.delivery,
            scale,
          );
          expect(marked, plain, reason: badge.name);
        }
        expectChromeText(tester, within: find.byType(ChatListRowCell));
      });
    }

    testWidgets('only the width gives way to the badges: a long preview is '
        'cut before them, at a text scale of $scale', (tester) async {
      final long = chat(1, preview: 'a line long enough to run past ' * 4);
      await previewOf(tester, long, null, scale);
      final free = tester.getSize(find.byType(ChatListPreviewText)).width;
      await previewOf(tester, long.copyWith(unreadCount: 3), null, scale);
      final cut = tester.getSize(find.byType(ChatListPreviewText)).width;
      expect(cut, lessThan(free));
      // The badge keeps its own top, beside the line.
      final badge = tester.getRect(find.byType(ChromeCounterBadge));
      final line = tester.getRect(find.byType(ChatListPreviewText));
      expect(badge.left, greaterThan(line.right));
      expect(badge.center.dy, closeTo(line.center.dy, 2));
    });
  }
}
