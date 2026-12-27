import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_md/flutter_md.dart' show MarkdownWidget;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart' show MediaBakedBlur;

import 'chat_list_support.dart';

void main() {
  final strings = ChromeStringsPresets.english.chatList;
  final russian = ChromeStringsPresets.russian.chatList;
  const photo = ContentKey.document('photo:1');
  const clip = ContentKey.document('video:1');

  MessagePreview media(
    MessagePreviewKind kind, {
    int count = 1,
    String caption = '',
    List<MessagePreviewThumb> thumbs = const [],
    String? fileName,
    String? emoji,
  }) => MessagePreview(
    kind: kind,
    count: count,
    text: RichText.plain(caption),
    thumbs: thumbs,
    fileName: fileName,
    emoji: emoji,
  );

  // Content kind × chat kind × own / other: the words a row reads.
  group('the line in words', () {
    final table =
        <
          ({
            String name,
            MessagePreview content,
            ChatKind kind,
            bool outgoing,
            String expected,
            bool media,
          })
        >[
          (
            name: 'words in a direct chat',
            content: MessagePreview.text('see you'),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'see you',
            media: false,
          ),
          (
            name: "words of someone else's in a group",
            content: MessagePreview.text('see you'),
            kind: ChatKind.group,
            outgoing: false,
            expected: 'Ann: see you',
            media: false,
          ),
          (
            name: "the user's words in a group",
            content: MessagePreview.text('on it'),
            kind: ChatKind.group,
            outgoing: true,
            expected: 'You: on it',
            media: false,
          ),
          (
            name: "the user's words in a direct chat: no You",
            content: MessagePreview.text('on it'),
            kind: ChatKind.direct,
            outgoing: true,
            expected: 'on it',
            media: false,
          ),
          (
            name: 'a channel post: no prefix',
            content: MessagePreview.text('news'),
            kind: ChatKind.channel,
            outgoing: true,
            expected: 'news',
            media: false,
          ),
          (
            name: 'a photo to be opened once',
            content: const MessagePreview(
              kind: MessagePreviewKind.photo,
              viewOnce: true,
            ),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'Self-destructing photo',
            media: true,
          ),
          (
            name: 'a video to be opened once',
            content: const MessagePreview(
              kind: MessagePreviewKind.video,
              viewOnce: true,
            ),
            kind: ChatKind.group,
            outgoing: true,
            expected: 'You: Self-destructing video',
            media: true,
          ),
          (
            name: 'a photo',
            content: media(MessagePreviewKind.photo),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'Photo',
            media: true,
          ),
          (
            name: 'a photo with a caption and its thumb: no emoji',
            content: media(
              MessagePreviewKind.photo,
              caption: 'At noon',
              thumbs: [const MessagePreviewThumb(photo)],
            ),
            kind: ChatKind.group,
            outgoing: false,
            expected: 'Ann: At noon',
            media: false,
          ),
          (
            name: 'a photo with a caption, no thumb: the emoji names it',
            content: media(MessagePreviewKind.photo, caption: 'At noon'),
            kind: ChatKind.direct,
            outgoing: false,
            expected: '🖼 At noon',
            media: false,
          ),
          (
            name: 'a video',
            content: media(MessagePreviewKind.video),
            kind: ChatKind.direct,
            outgoing: true,
            expected: 'Video',
            media: true,
          ),
          (
            name: 'a GIF',
            content: media(MessagePreviewKind.gif),
            kind: ChatKind.group,
            outgoing: true,
            expected: 'You: GIF',
            media: true,
          ),
          (
            name: 'an album of photos',
            content: media(MessagePreviewKind.photo, count: 3),
            kind: ChatKind.direct,
            outgoing: false,
            expected: '3 photos',
            media: true,
          ),
          (
            name: 'an album of videos',
            content: media(MessagePreviewKind.video, count: 2),
            kind: ChatKind.direct,
            outgoing: false,
            expected: '2 media',
            media: true,
          ),
          (
            name: 'a mixed album',
            content: media(
              MessagePreviewKind.media,
              count: 3,
              thumbs: [
                const MessagePreviewThumb(photo),
                const MessagePreviewThumb(clip),
              ],
            ),
            kind: ChatKind.direct,
            outgoing: false,
            expected: '3 media',
            media: true,
          ),
          (
            name: 'a named file',
            content: media(MessagePreviewKind.file, fileName: 'report.pdf'),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'report.pdf',
            media: true,
          ),
          (
            name: 'a file without a name',
            content: media(MessagePreviewKind.file),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'File',
            media: true,
          ),
          (
            name: 'a file with a caption',
            content: media(MessagePreviewKind.file, caption: 'the draft'),
            kind: ChatKind.direct,
            outgoing: false,
            expected: '📎 the draft',
            media: false,
          ),
          (
            name: 'a sticker: its emoji, then the word',
            content: media(MessagePreviewKind.sticker, emoji: '🦆'),
            kind: ChatKind.group,
            outgoing: false,
            expected: 'Ann: 🦆 Sticker',
            media: true,
          ),
          (
            name: 'a sticker of no known emoji',
            content: media(MessagePreviewKind.sticker),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'Sticker',
            media: true,
          ),
          (
            name: 'a voice message',
            content: media(MessagePreviewKind.voice),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'Voice message',
            media: true,
          ),
          (
            name: 'a round video',
            content: media(MessagePreviewKind.roundVideo),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'Video message',
            media: true,
          ),
          (
            name: 'a song',
            content: media(MessagePreviewKind.music, caption: 'Band - Song'),
            kind: ChatKind.direct,
            outgoing: false,
            expected: '🎧 Band - Song',
            media: true,
          ),
          (
            name: 'a poll: its question after the poll mark',
            content: media(MessagePreviewKind.poll, caption: 'Lunch?'),
            kind: ChatKind.group,
            outgoing: true,
            expected: 'You: 📊 Lunch?',
            media: true,
          ),
          (
            name: "an album of files: the first file's name",
            content: media(
              MessagePreviewKind.file,
              count: 3,
              fileName: 'report.pdf',
            ),
            kind: ChatKind.group,
            outgoing: false,
            expected: 'Ann: report.pdf',
            media: true,
          ),
          (
            name: 'an album of files with a caption: the caption after 📎',
            content: media(
              MessagePreviewKind.file,
              count: 2,
              caption: 'the drafts',
              fileName: 'a.pdf',
            ),
            kind: ChatKind.direct,
            outgoing: false,
            expected: '📎 the drafts',
            media: false,
          ),
          (
            name: 'a location',
            content: media(MessagePreviewKind.location),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'Location',
            media: true,
          ),
          (
            name: 'a contact',
            content: media(MessagePreviewKind.contact),
            kind: ChatKind.direct,
            outgoing: false,
            expected: 'Contact',
            media: true,
          ),
          (
            name: 'a GIF',
            content: media(
              MessagePreviewKind.gif,
              thumbs: [const MessagePreviewThumb(clip, plays: true)],
            ),
            kind: ChatKind.channel,
            outgoing: false,
            expected: 'GIF',
            media: true,
          ),
          (
            name: 'a photo with a caption: the thumb says what it is',
            content: media(
              MessagePreviewKind.photo,
              caption: 'at noon',
              thumbs: [const MessagePreviewThumb(photo)],
            ),
            kind: ChatKind.direct,
            outgoing: true,
            expected: 'at noon',
            media: false,
          ),
          (
            name: 'a voice message with a caption: after 🎤',
            content: media(MessagePreviewKind.voice, caption: 'listen'),
            kind: ChatKind.direct,
            outgoing: false,
            expected: '🎤 listen',
            media: false,
          ),
          for (final (kind, words) in const [
            (MessagePreviewKind.photo, 'Photo has expired'),
            (MessagePreviewKind.video, 'Video has expired'),
            (MessagePreviewKind.voice, 'Expired voice message'),
            (MessagePreviewKind.roundVideo, 'Expired video message'),
          ])
            (
              name:
                  'a ${kind.name} gone once it was opened, the own one in a '
                  'group: no prefix and no thumb',
              content: MessagePreview(
                kind: kind,
                text: const RichText.plain('look'),
                thumbs: const [MessagePreviewThumb(photo)],
                viewOnce: true,
              ).toSpent(),
              kind: ChatKind.group,
              outgoing: true,
              expected: words,
              media: true,
            ),
          (
            name: 'a service line in a group: no prefix',
            content: media(MessagePreviewKind.service, caption: 'Ann joined'),
            kind: ChatKind.group,
            outgoing: false,
            expected: 'Ann joined',
            media: true,
          ),
        ];
    for (final row in table) {
      test(row.name, () {
        final line = ChatListPreviewLine.of(
          ChatListRow.of(
            chat(
              1,
              kind: row.kind,
              outgoing: row.outgoing,
              content: row.content,
            ),
          ),
          strings,
        );
        expect(line.plainText(), row.expected);
        expect(line.media, row.media);
      });
    }

    test('a draft: its prefix and words, no thumbs', () {
      final line = ChatListPreviewLine.of(
        ChatListRow.of(
          chat(
            1,
            kind: ChatKind.group,
            content: media(
              MessagePreviewKind.photo,
              thumbs: [const MessagePreviewThumb(photo)],
            ),
            draft: ChatDraft(
              text: const RichText.plain('half\nwritten'),
              date: minutesAgo(0),
            ),
          ),
        ),
        strings,
      );
      expect(line.plainText(), 'Draft: half written');
      expect(line.prefixKind, ChatListPrefixKind.draft);
      expect(line.thumbs, isEmpty);
    });

    test('a spoiler reads as hidden', () {
      final line = ChatListPreviewLine.of(
        ChatListRow.of(
          chat(
            1,
            content: MessagePreview(
              text: RichText('the end is near', const [
                Entity(4, 3, EntityKind.spoiler),
              ]),
            ),
          ),
        ),
        strings,
      );
      expect(line.plainText(), 'the … is near');
    });

    test('Russian words', () {
      final line = ChatListPreviewLine.of(
        ChatListRow.of(
          chat(1, content: media(MessagePreviewKind.photo, count: 5)),
        ),
        russian,
      );
      expect(line.plainText(), '5 фотографий');
    });
  });

  group('drawn', () {
    Future<void> pumpRow(
      WidgetTester tester,
      ChatSummary summary, {
      double width = 400,
      double textScale = 1,
    }) => tester.pumpWidget(
      chatListHost(
        ChatListRowCell(row: ChatListRow.of(summary), now: chatListNow),
        width: width,
        height: 80,
        textScale: textScale,
      ),
    );

    final rows = <String, ChatSummary>{
      'an emoji-only top': chat(1, preview: '😀😀😀'),
      'a sticker, named by its emoji, no thumb': chat(
        2,
        content: media(MessagePreviewKind.sticker, emoji: '🦆'),
      ),
      'a photo with a caption': chat(
        3,
        kind: ChatKind.group,
        content: media(
          MessagePreviewKind.photo,
          caption: 'At noon',
          thumbs: [const MessagePreviewThumb(photo)],
        ),
      ),
      'an album of three thumbs': chat(
        4,
        content: media(
          MessagePreviewKind.media,
          count: 4,
          thumbs: [
            const MessagePreviewThumb(photo),
            const MessagePreviewThumb(clip, plays: true),
            const MessagePreviewThumb(photo, spoiler: true),
          ],
        ),
      ),
      'formatted text': chat(
        5,
        content: MessagePreview(
          text: RichText('bold italic code struck', const [
            Entity(0, 4, EntityKind.bold),
            Entity(5, 6, EntityKind.italic),
            Entity(12, 4, EntityKind.code),
            Entity(17, 6, EntityKind.strike),
          ]),
        ),
      ),
      'a spoiler': chat(
        6,
        content: MessagePreview(
          text: RichText('the end is near', const [
            Entity(4, 3, EntityKind.spoiler),
          ]),
        ),
      ),
      'a long text over many lines': chat(
        7,
        kind: ChatKind.group,
        sender: 'Somebody With A Long Name',
        content: MessagePreview(
          text: MessagePreview.oneLine(
            RichText.plain('${'word ' * 40}\n\n${'more ' * 40}'),
          ),
        ),
      ),
    };

    for (final MapEntry(key: name, value: summary) in rows.entries) {
      testWidgets('$name: one line, the chrome text, no overflow at 320 × 2', (
        tester,
      ) async {
        await pumpRow(tester, summary, width: 320, textScale: 2);
        expect(tester.takeException(), isNull);
        expectChromeText(tester, within: find.byType(ChatListRowCell));
      });
    }

    testWidgets('thumbs draw before the words; a sticker draws none', (
      tester,
    ) async {
      await pumpRow(tester, rows['an album of three thumbs']!);
      expect(
        find.descendant(
          of: find.byType(ChatListRowCell),
          matching: find.byType(ClipRRect),
        ),
        findsNWidgets(3),
      );
      expect(find.byType(MediaBakedBlur), findsOneWidget);
      await pumpRow(tester, rows['a sticker, named by its emoji, no thumb']!);
      expect(find.byType(ClipRRect), findsNothing);
      expect(previewText('🦆 Sticker'), findsOneWidget);
    });

    testWidgets('the media name is in the media colour', (tester) async {
      await pumpRow(tester, chat(1, content: media(MessagePreviewKind.photo)));
      final tokens = ChromeThemeScope.chatListOf(
        tester.element(find.byType(ChatListRowCell)),
      );
      final preview = tester.widget<MarkdownWidget>(previewText('Photo'));
      expect(preview.theme!.textStyle.color, tokens.mediaText);
    });
  });
}
