import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

void main() {
  ChatDraft draft(String text, {int ago = 0}) =>
      ChatDraft(text: RichText.plain(text), date: minutesAgo(ago));

  group('preview and prefix', () {
    final table =
        <
          String,
          (ChatSummary, {bool draft, String preview, ChatRowSender sender})
        >{
          'a direct chat: no prefix': (
            chat(1),
            draft: false,
            preview: 'hello',
            sender: const ChatRowSender.none(),
          ),
          "a group, someone else's: their name": (
            chat(1, kind: ChatKind.group, sender: 'Bob'),
            draft: false,
            preview: 'hello',
            sender: const ChatRowSender.named('Bob'),
          ),
          "a group, the user's: You": (
            chat(1, kind: ChatKind.group, outgoing: true),
            draft: false,
            preview: 'hello',
            sender: const ChatRowSender.you(),
          ),
          'a channel: no prefix': (
            chat(1, kind: ChatKind.channel),
            draft: false,
            preview: 'hello',
            sender: const ChatRowSender.none(),
          ),
          'a draft stands in the top message': (
            chat(1, kind: ChatKind.group, draft: draft('typing', ago: 5)),
            draft: true,
            preview: 'typing',
            sender: const ChatRowSender.none(),
          ),
          'an empty draft does not show': (
            chat(1, draft: draft('  ')),
            draft: false,
            preview: 'hello',
            sender: const ChatRowSender.none(),
          ),
          'a draft yields to an unread message after it': (
            chat(1, ago: 1, unread: 1, draft: draft('typing', ago: 5)),
            draft: false,
            preview: 'hello',
            sender: const ChatRowSender.none(),
          ),
          'a draft stays over a read message after it': (
            chat(1, ago: 1, draft: draft('typing', ago: 5)),
            draft: true,
            preview: 'typing',
            sender: const ChatRowSender.none(),
          ),
          'a group service line: no prefix': (
            chat(
              1,
              kind: ChatKind.group,
              sender: '',
              content: const MessagePreview(
                kind: MessagePreviewKind.service,
                text: RichText.plain('Ann joined'),
              ),
            ),
            draft: false,
            preview: 'Ann joined',
            sender: const ChatRowSender.none(),
          ),
          'a group message without a sender name: no empty prefix': (
            chat(1, kind: ChatKind.group, sender: '  '),
            draft: false,
            preview: 'hello',
            sender: const ChatRowSender.none(),
          ),
          'a draft over several lines reads as one': (
            chat(1, draft: draft('one\n\ntwo')),
            draft: true,
            preview: 'one two',
            sender: const ChatRowSender.none(),
          ),
          'a blank draft does not show': (
            chat(1, draft: draft(' \n ')),
            draft: false,
            preview: 'hello',
            sender: const ChatRowSender.none(),
          ),
          'no top message: nothing to preview': (
            chat(1, noTop: true),
            draft: false,
            preview: '',
            sender: const ChatRowSender.none(),
          ),
        };
    for (final MapEntry(key: name, value: expected) in table.entries) {
      test(name, () {
        final row = ChatListRow.of(expected.$1);
        expect(row.draft, expected.draft);
        expect(row.preview.text.plain, expected.preview);
        expect(row.sender, expected.sender);
      });
    }

    test('drafts off (search) shows the top message', () {
      final row = ChatListRow.of(chat(1, draft: draft('x')), drafts: false);
      expect(row.draft, isFalse);
      expect(row.preview.text.plain, 'hello');
    });

    test('the date is the draft date while the draft shows', () {
      final summary = chat(1, ago: 30, draft: draft('x', ago: 2));
      expect(ChatListRow.of(summary).date, minutesAgo(2));
    });
  });

  group('delivery mark', () {
    final table = <String, (ChatSummary, ChatDeliveryMark?, ChatDeliveryMark)>{
      'incoming: none': (chat(1), null, ChatDeliveryMark.none),
      'outgoing, unread by others: sent': (
        chat(1, outgoing: true, topId: 10, readOutbox: 9),
        null,
        ChatDeliveryMark.sent,
      ),
      'outgoing, read up to it: read': (
        chat(1, outgoing: true, topId: 10, readOutbox: 10),
        null,
        ChatDeliveryMark.read,
      ),
      'a channel post: read': (
        chat(1, kind: ChatKind.channel, outgoing: true),
        null,
        ChatDeliveryMark.read,
      ),
      "the host's mark wins: sending": (
        chat(1, outgoing: true, readOutbox: 99),
        ChatDeliveryMark.sending,
        ChatDeliveryMark.sending,
      ),
      "the host's mark on an incoming top: none": (
        chat(1),
        ChatDeliveryMark.failed,
        ChatDeliveryMark.none,
      ),
      'a draft hides the mark': (
        chat(1, outgoing: true, draft: draft('x')),
        null,
        ChatDeliveryMark.none,
      ),
    };
    for (final MapEntry(key: name, value: (summary, host, mark))
        in table.entries) {
      test(name, () {
        expect(ChatListRow.of(summary, delivery: host).delivery, mark);
      });
    }
  });

  group('badges', () {
    test('the unread count', () {
      final row = ChatListRow.of(chat(1, unread: 3));
      expect(
        (row.unreadCount, row.markedUnread, row.counted),
        (3, false, true),
      );
    });

    test('marked unread with nothing unread: a dot', () {
      final row = ChatListRow.of(chat(1, markedUnread: true));
      expect((row.unreadCount, row.markedUnread, row.counted), (0, true, true));
    });

    test('marked unread with a count: the count', () {
      final row = ChatListRow.of(chat(1, unread: 2, markedUnread: true));
      expect((row.unreadCount, row.markedUnread), (2, false));
    });

    test('a mention: the @ badge', () {
      expect(ChatListRow.of(chat(1, unread: 1, mentions: 1)).mentioned, true);
    });

    test('unread reactions: the heart, unless failed or with no message', () {
      ChatSummary reacted({bool noTop = false, bool outgoing = false}) => chat(
        1,
        noTop: noTop,
        outgoing: outgoing,
      ).copyWith(unreadReactions: 2);
      final table = <String, (ChatListRow, bool)>{
        'reactions': (ChatListRow.of(reacted()), true),
        'none': (ChatListRow.of(chat(1)), false),
        'no message': (ChatListRow.of(reacted(noTop: true)), false),
        'failed': (
          ChatListRow.of(
            reacted(outgoing: true),
            delivery: ChatDeliveryMark.failed,
          ),
          false,
        ),
        'muted keeps it (grey)': (
          ChatListRow.of(reacted().copyWith(muted: true)),
          true,
        ),
      };
      for (final MapEntry(key: name, value: (row, shown)) in table.entries) {
        expect(row.reacted, shown, reason: name);
      }
    });

    test('failed replaces every badge', () {
      final row = ChatListRow.of(
        chat(1, outgoing: true, unread: 4, mentions: 1),
        delivery: ChatDeliveryMark.failed,
      );
      expect(row.failed, isTrue);
      expect((row.counted, row.mentioned), (false, false));
    });

    test('muted and pinned are the summary marks', () {
      final row = ChatListRow.of(chat(1, muted: true, pinned: 0));
      expect((row.muted, row.pinned), (true, true));
    });
  });
}
