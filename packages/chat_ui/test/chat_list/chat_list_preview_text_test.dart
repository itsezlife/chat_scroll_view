import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_md/flutter_md.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show PlaybackClock;
import 'package:mpx_core/testing.dart';

import 'chat_list_support.dart';

void main() {
  const photo = ContentKey.document('photo:1');
  const clip = ContentKey.document('video:1');
  const custom = ContentKey.document('emoji:7');

  final spoiler = chat(
    1,
    content: MessagePreview(
      text: RichText('the end is near', const [
        Entity(4, 3, EntityKind.spoiler),
      ]),
    ),
  );

  final hiddenAlbum = chat(
    2,
    content: const MessagePreview(
      kind: MessagePreviewKind.media,
      count: 3,
      thumbs: [
        MessagePreviewThumb(photo, spoiler: true),
        MessagePreviewThumb(clip, plays: true),
        MessagePreviewThumb(clip, plays: true, spoiler: true),
      ],
    ),
  );

  Future<void> pumpRow(
    WidgetTester tester,
    ChatSummary summary, {
    double width = 400,
    double textScale = 1,
    VoidCallback? onTap,
    ContentAssetScope? scope,
  }) {
    Widget row = ChatListRowCell(
      row: ChatListRow.of(summary),
      now: chatListNow,
      onTap: onTap,
    );
    if (scope != null) row = ContentAssetProvider(scope: scope, child: row);
    return tester.pumpWidget(
      chatListHost(row, width: width, height: 80, textScale: textScale),
    );
  }

  MarkdownWidget previewOf(WidgetTester tester) => tester.widget(
    find.descendant(
      of: find.byType(ChatListPreviewText),
      matching: find.byType(MarkdownWidget),
    ),
  );

  List<MD$Span> spansOf(MarkdownWidget preview) =>
      (preview.markdown.blocks.single as MD$Paragraph).spans;

  group('the words', () {
    testWidgets('a spoiler lies under the engine dust, not under a block, and '
        'a tap opens the row instead of revealing it', (tester) async {
      var taps = 0;
      await pumpRow(tester, spoiler, onTap: () => taps++);
      final preview = previewOf(tester);
      final hidden = spansOf(
        preview,
      ).where((span) => span.style.contains(MD$Style.spoiler));
      expect(hidden.single.text, 'end');
      final spoilers = preview.spoilerController!;
      // A hidden spoiler that moves is mounted: the dust, asking for frames.
      expect(spoilers.wantsTicks.value, isTrue);
      expect(spoilers.isRevealed(preview.documentId!), isFalse);
      expect(spoilers.tapReveals, isFalse);

      // The line takes no pointer: the tap lands on the row under it.
      await tester.tap(find.byType(ChatListPreviewText), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(spoilers.isRevealed(preview.documentId!), isFalse);
      expectChromeText(tester, within: find.byType(ChatListRowCell));
    });

    testWidgets('one line: words past the width end in an ellipsis', (
      tester,
    ) async {
      await pumpRow(
        tester,
        chat(3, preview: 'a line long enough to run past the row ' * 4),
        width: 320,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final preview = previewOf(tester);
      final words = preview.markdown.markdown;
      expect(words, endsWith('…'));
      expect(words, isNot(endsWith(' …')));
      final box = tester.renderObject<RenderBox>(find.byWidget(preview));
      // One line of 15 at a 1.2 line height, doubled.
      expect(box.size.height, closeTo(15 * 1.2 * 2, 1));
      expect(
        box.size.width,
        lessThanOrEqualTo(
          tester.getSize(find.byType(ChatListPreviewText)).width,
        ),
      );
    });

    testWidgets('words that fit are not cut', (tester) async {
      await pumpRow(tester, chat(4, preview: 'short'));
      expect(previewOf(tester).markdown.markdown, 'short');
    });

    testWidgets('an inline emoji is the engine embed of its key', (
      tester,
    ) async {
      final scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
      addTearDown(scope.dispose);
      await pumpRow(
        tester,
        chat(
          5,
          content: MessagePreview(
            text: RichText('hi 😺 there', const [
              Entity(3, 2, EntityKind$InlineContent(custom)),
            ]),
          ),
        ),
        scope: scope,
      );
      final preview = previewOf(tester);
      expect(preview.embedResolver, isNotNull);
      final embed = spansOf(
        preview,
      ).singleWhere((span) => span.style.contains(MD$Style.image));
      expect(embed.text, '😺');
      expect(embed.extra?['src'], custom.encoded);
      // The old path drew each emoji as a widget of its own.
      expect(
        find.descendant(
          of: find.byType(ChatListPreviewText),
          matching: find.byType(ContentAssetView),
        ),
        findsNothing,
      );
    });

    test('the cut keeps an embed whole and maps it back to its words', () {
      final spans = ChatListPreviewMarkdown.spansOf(
        prefix: 'Ann',
        body: RichText('😺${' word' * 60}', const [
          Entity(0, 2, EntityKind$InlineContent(custom)),
        ]),
      );
      final theme = MarkdownThemeData(
        textStyle: const TextStyle(fontSize: 15),
        textDirection: TextDirection.ltr,
      );
      final fit = ChatListPreviewMarkdown.fit(
        spans,
        theme: theme,
        maxWidth: 200,
        embeds: true,
      );
      expect(fit.cut, isTrue);
      expect(fit.spans.first.text, 'Ann: ');
      expect(fit.spans[1].text, '😺');
      expect(fit.spans.last.text, '…');
      expect(fit.width, 200);
    });
  });

  group('the thumbs', () {
    testWidgets('a hidden thumb is blurred under the media spoiler dust, '
        'without the play glyph', (tester) async {
      await pumpRow(tester, hiddenAlbum);
      final dust = tester
          .widgetList<MediaSpoilerParticles>(find.byType(MediaSpoilerParticles))
          .toList();
      expect(dust, hasLength(2));
      expect(dust.first.look, ChatListPreviewText.thumbSpoilerLook);
      expect(
        ChatListPreviewText.thumbSpoilerLook.particleColor,
        const Color(0xFFFFFFFF).withAlpha(0x53),
      );
      expect(find.byType(MediaBakedBlur), findsNWidgets(2));
      // One play glyph: the clip that is not hidden.
      final glyphs = find.descendant(
        of: find.byType(ChatListPreviewText),
        matching: find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.size == const Size(7, 8),
        ),
      );
      expect(glyphs, findsOneWidget);
      expectChromeText(tester, within: find.byType(ChatListRowCell));
    });

    testWidgets('no overflow at 320 with text at 2x', (tester) async {
      await pumpRow(tester, hiddenAlbum, width: 320, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  });

  group('motion', () {
    late ManualPlaybackTickSource ticks;
    late PlaybackClock clock;
    late ContentAssetScope scope;

    setUp(() {
      ticks = ManualPlaybackTickSource();
      clock = PlaybackClock(ticks: ticks);
      scope = ContentAssetScope.withMedia(
        producer: FakeAssetProducer(),
        clock: clock,
      );
      addTearDown(scope.dispose);
    });

    Future<ChatListRig> pumpList(
      WidgetTester tester, {
      bool reduceMotion = false,
    }) async {
      final rig = await ChatListRig.create(
        cached: [
          spoiler,
          for (var n = 2; n < 30; n++) n == 2 ? hiddenAlbum : chat(n, ago: n),
        ],
      );
      addTearDown(rig.dispose);
      unawaited(rig.data.load());
      await tester.pumpWidget(
        chatListHost(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: reduceMotion),
              child: ContentAssetProvider(
                scope: scope,
                child: ChatListView(
                  dataSource: rig.data,
                  controller: rig.controller,
                  now: () => chatListNow,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return rig;
    }

    MarkdownSpoilerController spoilersOf(WidgetTester tester) => tester
        .widget<MarkdownWidget>(previewText('the end is near'))
        .spoilerController!;

    // The time the first hidden thumb's dust is at, read live.
    Duration Function() thumbTimeOf(WidgetTester tester) {
      final elapsed = tester
          .widget<MediaSpoilerParticles>(
            find.byType(MediaSpoilerParticles).first,
          )
          .elapsed;
      return () => elapsed.value;
    }

    testWidgets('the dust of words and thumbs moves on the scope clock, and '
        'stops while the list scrolls', (tester) async {
      await pumpList(tester);
      final spoilers = spoilersOf(tester);
      final thumbTime = thumbTimeOf(tester);
      expect(ticks.isRunning, isTrue);

      ticks
        ..tick(Duration.zero)
        ..tick(const Duration(milliseconds: 100))
        ..tick(const Duration(milliseconds: 200));
      final words = spoilers.elapsed;
      final thumbs = thumbTime();
      expect(words, greaterThan(Duration.zero));
      expect(thumbs, greaterThan(Duration.zero));

      // A drag held mid-scroll: the list holds the fast-scroll pause.
      final drag = await tester.startGesture(
        tester.getCenter(find.byType(ChatListView)),
      );
      await drag.moveBy(const Offset(0, -30));
      await tester.pump();
      await drag.moveBy(const Offset(0, -30));
      await tester.pump();
      expect(clock.isPaused, isTrue);
      expect(ticks.isRunning, isFalse);
      ticks.tick(const Duration(milliseconds: 900));
      expect(spoilers.elapsed, words);
      expect(thumbTime(), thumbs);

      await drag.up();
      await tester.pumpAndSettle();
      expect(clock.isPaused, isFalse);
      expect(ticks.isRunning, isTrue);
      ticks
        ..tick(const Duration(milliseconds: 1000))
        ..tick(const Duration(milliseconds: 1100));
      expect(spoilers.elapsed, greaterThan(words));
      expect(thumbTime(), greaterThan(thumbs));
    });

    testWidgets('under reduced motion nothing asks for frames', (tester) async {
      await pumpList(tester, reduceMotion: true);
      expect(spoilersOf(tester).wantsTicks.value, isFalse);
      expect(ticks.isRunning, isFalse);
      final thumbTime = thumbTimeOf(tester);
      ticks.tick(const Duration(milliseconds: 500));
      expect(thumbTime(), Duration.zero);
    });
  });
}
