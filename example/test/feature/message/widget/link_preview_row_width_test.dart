/// The width of a message with a link preview: one rule for every platform,
/// window and side. The bubble is as wide as the widest of its text, its
/// card, its name and its reactions, never past its row's cap; the card and
/// the time go to its end; the text wraps.
///
/// **Seam:** `MessageBubble` rows of a mounted `ChatScrollView` under the
/// window's `ChatWidthTheme`; the painted rects of the bubble, the text, the
/// card, the chips and the time.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_row_frame.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionChips;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/test_l10n.dart';

const _short = 'x.dev';
const _long =
    'The card above the text, and more words than one line takes on any '
    'window: https://dart.dev/overview';

/// The page's own text: narrower than a phone's row, or wider than any.
enum _Page { narrow, wide }

enum _Photo { none, small, large }

const _thumb = ReactionCount(Reaction.emoji('👍'), count: 1);

typedef _Case = ({
  String text,
  bool above,
  _Page page,
  _Photo photo,
  int reactions,
});

final class _Row {
  _Row(this.tester, this.source);

  static Future<_Row> pump(
    WidgetTester tester, {
    required MessageMediaPolicy policy,
    required double width,
    required bool own,
    required _Case of,
    TextDirection direction = TextDirection.ltr,
  }) async {
    final scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    final emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    final state = MessageMediaState();
    final media = MessageMediaBinding(
      chatId: const ChatId('chat-1'),
      resolver: FakeLinkPreviewResolver(),
      policy: policy,
    );
    final host = MessageBodyContext(
      documents: BundledDocuments.document,
      stickerFor: AnimatedEmojiPack.stickerFor,
      assets: scope,
      policy: emoji,
      media: media,
    );
    final selection = ChatSelectionController(chatId: 'chat-1');
    final controller = ChatScrollController();
    final url = Uri.parse('https://dart.dev/overview');
    final wide = of.page == _Page.wide;
    final source = GeneratedChatDataSource(messageCount: 1)
      ..upsertMessages([
        SeedMediaMessage(
          body: of.text,
          invertMedia: of.above,
          linkPreview: MessageLinkPreview(
            options: LinkPreviewOptions(url: url),
            page: LinkPreview(
              url: url,
              siteName: 'D',
              title: wide ? 'The overview of the language and its tools' : 'O',
              description: RichText.plain(
                wide ? 'A language for fast apps on any platform. ' * 4 : 'A.',
              ),
              photo: of.photo == _Photo.none
                  ? null
                  : BundledPhotos.pebble.descriptor,
              hasLargeMedia: of.photo == _Photo.large,
              type: of.photo == _Photo.large ? 'photo' : 'article',
            ),
          ),
        ).toMessage(
          id: 0,
          sender: const SeedPerson(UserId(SeedPerson.firstId), 'Alice'),
          time: DateTime.utc(2026),
        ),
      ]);
    [
      source.dispose,
      controller.dispose,
      selection.dispose,
      media.dispose,
      state.dispose,
      emoji.dispose,
      scope.dispose,
    ].forEach(addTearDown);
    tester.view
      ..physicalSize = Size(width, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final row = _Row(tester, source);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: TestL10n.chrome,
            child: ChatWidthTheme(child: child!),
          ),
        ),
        home: Directionality(
          textDirection: direction,
          child: ContentAssetProvider(
            scope: scope,
            child: MessageMediaStateScope(
              state: state,
              child: Scaffold(
                body: ChatScrollView(
                  dataSource: source,
                  controller: controller,
                  selectionController: selection,
                  messageBuilder: (context, id, message, status, run) =>
                      switch (message) {
                        final message? => MessageBubble(
                          isOutgoing: own,
                          message: message,
                          runLayout: run,
                          selection: selection,
                          host: host,
                        ),
                        null => const SizedBox(height: 40),
                      },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await row.settle();
    if (of.reactions > 0) await row.react(of.reactions);
    return row;
  }

  final WidgetTester tester;
  final GeneratedChatDataSource source;

  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> react(int count) async {
    show(count);
    await settle();
  }

  void show(int count) {
    source.updateMessage(
      (source.getMessage(0)! as ChatMessage$User).withReactions(
        count == 0
            ? null
            : MessageReactions([
                _thumb,
                for (final emoji in '❤️,🔥,🥰,👏,😁'.split(',').take(count - 1))
                  ReactionCount(Reaction.emoji(emoji), count: 1),
              ]),
      ),
    );
  }

  // The bubble: what is painted under the text.
  Rect get bubble => tester.getRect(find.byType(MediaBubbleBox));
  Rect get text => tester.getRect(find.byType(ChatMarkdownBody));
  Rect get card =>
      tester.getRect(find.byKey(const ValueKey('linkPreviewCard')));
  Rect get time => tester.getRect(find.byType(MessageMeta));

  /// The widest a bubble of this row may be, by the theme every row follows.
  double get cap {
    final frame = find.byType(MessageRowFrame);
    final widget = tester.widget<MessageRowFrame>(frame);
    return widget.theme.bubbleCap(
      tester.getSize(frame).width,
      hasAvatarGutter: !widget.outgoing,
    );
  }

  /// Everything of the message is in its bubble, and the bubble in its row.
  void expectWhole(String what) {
    final page = Offset.zero & (tester.view.physicalSize);
    expect(bubble.width, lessThanOrEqualTo(cap + .01), reason: what);
    expect(bubble.left, greaterThanOrEqualTo(page.left), reason: what);
    expect(bubble.right, lessThanOrEqualTo(page.right), reason: what);
    for (final (name, rect) in [
      ('text', text),
      ('card', card),
      ('time', time),
    ]) {
      expect(rect.left, greaterThan(bubble.left), reason: '$name, $what');
      expect(rect.right, lessThan(bubble.right), reason: '$name, $what');
    }
  }
}

void main() {
  final platforms = <(String, MessageMediaPolicy, List<double>)>[
    ('android', const MessageMediaPolicy.android(), [360, 384, 700]),
    ('ios', const MessageMediaPolicy.ios(), [390]),
    ('desktop', const MessageMediaPolicy.desktop(), [420, 700, 1400]),
    ('web', MessageMediaPolicy.web(), [400, 1400]),
  ];
  final cases = <_Case>[
    for (final text in [_short, _long])
      for (final above in [false, true])
        for (final page in _Page.values)
          for (final photo in _Photo.values)
            for (final reactions in [0, 1])
              (
                text: text,
                above: above,
                page: page,
                photo: photo,
                reactions: reactions,
              ),
  ];

  // Runs [check] over a row of each case and tells every one that fails.
  Future<void> forEachCase(
    WidgetTester tester, {
    required MessageMediaPolicy policy,
    required double width,
    required bool own,
    required void Function(_Row row, _Case of, String what) check,
  }) async {
    final failed = <String>[];
    for (final of in cases) {
      final row = await _Row.pump(
        tester,
        policy: policy,
        width: width,
        own: own,
        of: of,
      );
      final what =
          '${of.text == _long ? 'long' : 'short'} text, card '
          '${of.above ? 'above' : 'below'}, ${of.page.name} page, photo '
          '${of.photo.name}, ${of.reactions} reactions';
      try {
        check(row, of, what);
      } on TestFailure catch (error) {
        failed.add('$what: $error');
      }
      await tester.pumpWidget(const SizedBox());
    }
    expect(failed, isEmpty, reason: '${failed.length} of ${cases.length}');
  }

  for (final (platform, policy, widths) in platforms)
    for (final width in widths)
      for (final own in [false, true]) {
        final row = '$platform, $width wide, ${own ? 'own' : "another's"}';

        testWidgets('$row: the bubble holds all of the message within its '
            'row, and the text wraps', (tester) async {
          await forEachCase(
            tester,
            policy: policy,
            width: width,
            own: own,
            check: (row, of, what) {
              row.expectWhole(what);
              if (of.text == _long) {
                expect(row.text.height, greaterThan(30), reason: what);
              }
            },
          );
        });

        testWidgets('$row: the bubble is as wide as what it holds, and the '
            'card and the time go to its end', (tester) async {
          await forEachCase(
            tester,
            policy: policy,
            width: width,
            own: own,
            check: (row, of, what) {
              final bubble = row.bubble;
              expect(
                row.card.right,
                moreOrLessEquals(
                  bubble.right -
                      policy.corners.bubbleInset -
                      policy.linkPreview.metrics.outerRight,
                  epsilon: 1.5,
                ),
                reason: 'the card ends with the bubble',
              );
              expect(bubble.right - row.time.right, lessThan(24));
              if (of.text == _short &&
                  of.page == _Page.narrow &&
                  of.photo != _Photo.large) {
                expect(bubble.width, lessThan(230));
              }
            },
          );
        });
      }

  testWidgets('a reaction changes the height, not the width, and going it '
      'gives the bubble back', (tester) async {
    for (final above in [false, true]) {
      final row = await _Row.pump(
        tester,
        policy: const MessageMediaPolicy.android(),
        width: 384,
        own: false,
        of: (
          text: _long,
          above: above,
          page: _Page.wide,
          photo: _Photo.small,
          reactions: 0,
        ),
      );
      final plain = row.bubble;
      await row.react(1);
      expect(row.bubble.width, plain.width);
      expect(find.byType(ReactionChips), findsOneWidget);
      await row.react(0);
      expect(row.bubble.size, plain.size);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a bubble narrower than its first reaction goes to the wider '
      'one along the change, and back', (tester) async {
    final row = await _Row.pump(
      tester,
      policy: const MessageMediaPolicy.android(),
      width: 384,
      own: false,
      of: (
        text: 'x',
        above: false,
        page: _Page.narrow,
        photo: _Photo.none,
        reactions: 0,
      ),
    );
    final plain = row.bubble.width;
    for (final to in [1, 0]) {
      final before = row.bubble.width;
      row.show(to);
      await tester.pump();
      await tester.pump();
      expect(row.bubble.width, moreOrLessEquals(before, epsilon: 1));
      await tester.pump(const Duration(milliseconds: 60));
      final middle = row.bubble.width;
      await row.settle();
      final after = row.bubble.width;
      expect(
        middle,
        inExclusiveRange(
          before < after ? before : after,
          before < after ? after : before,
        ),
      );
    }
    expect(row.bubble.width, plain);
  });

  testWidgets('a window dragged across the widths re-lays the row within '
      'each', (tester) async {
    final row = await _Row.pump(
      tester,
      policy: const MessageMediaPolicy.desktop(),
      width: 1400,
      own: false,
      of: (
        text: _long,
        above: true,
        page: _Page.wide,
        photo: _Photo.large,
        reactions: 1,
      ),
    );
    final wide = row.bubble.width;
    for (final width in [900.0, 700.0, 560.0, 380.0, 300.0, 1400.0]) {
      tester.view.physicalSize = Size(width, 1600);
      await row.settle();
      row.expectWhole('$width');
    }
    expect(row.bubble.width, wide);
  });

  testWidgets('from right to left the bubble keeps to its row as well', (
    tester,
  ) async {
    for (final own in [false, true]) {
      final row = await _Row.pump(
        tester,
        policy: const MessageMediaPolicy.android(),
        width: 384,
        own: own,
        direction: TextDirection.rtl,
        of: (
          text: _long,
          above: true,
          page: _Page.wide,
          photo: _Photo.small,
          reactions: 1,
        ),
      );
      row.expectWhole('own $own');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
