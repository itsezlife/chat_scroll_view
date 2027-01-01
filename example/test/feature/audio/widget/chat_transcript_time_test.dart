/// The words of a voice or of a round video never stand where the message's
/// time does: at rest, as they unfold, as more of them comes and as they go.
///
/// **Seam:** `ChatScreen` over the composed dependencies, its recogniser a
/// fake the test answers for.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/delivery_mark_motion.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart' show FakeClipRecogniser;

import '../../../support/heard_clips.dart';
import '../../../support/sound_screen_rig.dart';
import '../../../support/test_account.dart';

void main() {
  const step = Duration(milliseconds: 16);

  Finder within(SoundScreenRig rig, Type type) => find.descendant(
    of: find.ancestor(of: rig.row(59), matching: find.byType(MediaBubbleBox)),
    matching: find.byType(type),
  );

  // Without the pixel its box has over the digits and the checks: a line of the
  // test's font is as low as its letters, lower than that box on a desktop.
  Rect timeOf(WidgetTester tester, SoundScreenRig rig) {
    final box = tester.getRect(within(rig, DeliveryMeta));
    return Rect.fromLTRB(box.left, box.top + 1, box.right, box.bottom);
  }

  // Each line of the open words where it is on the page, all of it.
  List<Rect> linesOf(WidgetTester tester, SoundScreenRig rig) {
    final body = within(rig, ChatPlainTextBody);
    if (body.evaluate().isEmpty) return const [];
    final words = tester.widget<ChatPlainTextBody>(body);
    final box = tester.renderObject<RenderBox>(body);
    final painter = TextPainter(
      text: TextSpan(text: words.text, style: words.style),
      textDirection: Directionality.of(tester.element(body)),
      textScaler: words.scaler,
    )..layout(minWidth: box.size.width, maxWidth: box.size.width);
    expect(painter.height, moreOrLessEquals(box.size.height, epsilon: 1));
    final lines = [
      for (final line in painter.computeLineMetrics())
        MatrixUtils.transformRect(
          box.getTransformTo(null),
          Rect.fromLTWH(
            line.left,
            line.baseline - line.ascent,
            line.width,
            line.height,
          ),
        ),
    ];
    painter.dispose();
    return lines;
  }

  // What of [line] is painted under the clips between the words and the
  // bubble.
  Path shownOf(WidgetTester tester, SoundScreenRig rig, Rect line) {
    var shown = Path()..addRect(line);
    void cut(RenderObject from, Path clip) => shown = Path.combine(
      PathOperation.intersect,
      shown,
      clip.transform(from.getTransformTo(null).storage),
    );
    RenderObject? above = tester.renderObject(within(rig, ChatPlainTextBody));
    while (above != null && above is! RenderMediaBubbleBox) {
      if (above is RenderClipPath && above.clipper != null) {
        cut(above, above.clipper!.getClip(above.size));
      } else if (above is RenderClipRect) {
        final area = above.clipper?.getClip(above.size);
        cut(above, Path()..addRect(area ?? Offset.zero & above.size));
      }
      above = above.parent;
    }
    return shown;
  }

  double sizeOf(Path path) {
    final bounds = path.getBounds();
    return bounds.isEmpty ? 0 : bounds.width * bounds.height;
  }

  /// The words and the time of this frame are apart.
  void apart(WidgetTester tester, SoundScreenRig rig, String when) {
    final time = timeOf(tester, rig);
    for (final (index, line) in linesOf(tester, rig).indexed) {
      final both = Path.combine(
        PathOperation.intersect,
        shownOf(tester, rig, line),
        Path()..addRect(time),
      );
      expect(
        sizeOf(both),
        lessThan(0.5),
        reason: '$when: line $index at $line, the time at $time',
      );
    }
  }

  /// All of the words are seen, and the time is in the bubble.
  void whole(WidgetTester tester, SoundScreenRig rig, String when) {
    final bubble = tester.getRect(
      find.ancestor(of: rig.row(59), matching: find.byType(MediaBubbleBox)),
    );
    final time = timeOf(tester, rig);
    expect(bubble.expandToInclude(time), bubble, reason: when);
    for (final line in linesOf(tester, rig)) {
      expect(bubble.inflate(0.5).expandToInclude(line), bubble.inflate(0.5));
      final hidden = Path.combine(
        PathOperation.difference,
        Path()..addRect(line),
        shownOf(tester, rig, line),
      );
      expect(sizeOf(hidden), lessThan(0.5), reason: '$when: $line is cut');
      expect(line.overlaps(time.deflate(0.1)), isFalse, reason: '$when: $line');
    }
  }

  Future<void> eachFrame(
    WidgetTester tester,
    SoundScreenRig rig,
    String when,
  ) async {
    for (var i = 0; i < 45; i++) {
      await tester.pump(i == 0 ? Duration.zero : step);
      apart(tester, rig, '$when, frame $i');
    }
    await rig.settle();
    if (linesOf(tester, rig).isNotEmpty) whole(tester, rig, when);
  }

  Future<(SoundScreenRig, FakeClipRecogniser)> pump(
    WidgetTester tester, {
    required MediaItemKind kind,
    required bool isOwn,
    TextDirection direction = TextDirection.ltr,
    bool edited = false,
    String caption = '',
    bool reactions = false,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 832);
    addTearDown(tester.view.reset);
    final speech = FakeClipRecogniser(holds: true);
    final sound = kind == MediaItemKind.round
        ? BundledSounds.sunrise
        : BundledSounds.hello;
    final at = DateTime(2026, 12, 26, 10);
    final rig = await SoundScreenRig.pump(
      tester,
      speech: speech,
      direction: direction,
      ending: (files, self) => [
        ChatMessage$User(
          id: 59,
          sender: isOwn ? TestAccount.me.name : 'Ada',
          senderId: isOwn ? self : null,
          createdAt: at,
          updatedAt: edited ? at.add(const Duration(hours: 1)) : at,
          content: caption,
          hasMedia: true,
          reactions: reactions
              ? MessageReactions(const [
                  ReactionCount(Reaction.emoji('❤️'), count: 2),
                ])
              : null,
          media: [
            MediaItem(
              id: const MediaItemId('59.0'),
              descriptor: files.sound(sound),
              kind: kind,
              audio: sound.audio,
            ),
          ],
        ),
      ],
    );
    await rig.transfers();
    return (rig, speech);
  }

  Future<void> ask(WidgetTester tester, SoundScreenRig rig) async {
    await tester.tap(
      find.descendant(
        of: rig.row(59),
        matching: find.byType(MediaTranscriptGlyph),
      ),
    );
    await rig.settle();
  }

  Future<void> hear(
    WidgetTester tester,
    FakeClipRecogniser speech,
    String text, {
    bool isFinal = true,
  }) => tester.runAsync(
    () => speech.last.tell(
      isFinal ? HeardClips.heard(text) : HeardClips.hearing(text),
    ),
  );

  const texts = {
    'a word': 'Hello',
    'a short last line':
        'I am at the harbour now and the ferry is late again, so do not '
        'wait for me',
    'a long last line':
        'I am at the harbour now and the ferry is late again, so do not '
        'wait for me with the dinner, just begin with it',
    'one long word':
        'Donaudampfschifffahrtselektrizitätenhauptbetriebswerk'
        'bauunterbeamtengesellschaft',
    'emoji at the end': 'See you soon 👋🏽👩‍👩‍👧‍👦🎉🎉🎉🎉🎉🎉🎉🎉🎉🎉🎉',
    'right to left':
        'אני בנמל עכשיו והמעבורת שוב מאחרת אז אל תחכו לי עם ארוחת הערב',
    'a line break': 'One\nTwo\nThree',
  };

  testWidgets('on iOS too', (tester) async {
    for (final kind in [MediaItemKind.voice, MediaItemKind.round]) {
      for (final length in [
        'a word',
        'a short last line',
        'a long last line',
      ]) {
        final (rig, speech) = await pump(tester, kind: kind, isOwn: true);
        await ask(tester, rig);
        await hear(tester, speech, texts[length]!);
        await eachFrame(
          tester,
          rig,
          '${kind == MediaItemKind.round ? 'round' : 'voice'}, $length',
        );
        expect(linesOf(tester, rig), isNotEmpty);
        await rig.leave();
      }
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final kind in [MediaItemKind.voice, MediaItemKind.round]) {
    for (final isOwn in [true, false]) {
      final of =
          '${kind == MediaItemKind.round ? 'a round video' : 'a voice'}'
          ', ${isOwn ? 'own' : "another's"}';
      for (final direction in TextDirection.values) {
        testWidgets('$of, ${direction.name}: the words open beside the time', (
          tester,
        ) async {
          for (final MapEntry(key: name, value: text) in texts.entries) {
            final (rig, speech) = await pump(
              tester,
              kind: kind,
              isOwn: isOwn,
              direction: direction,
            );
            await ask(tester, rig);
            await hear(tester, speech, text);
            await eachFrame(tester, rig, name);
            expect(linesOf(tester, rig), isNotEmpty);
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 600)),
            );
            await tester.tap(
              find.descendant(
                of: rig.row(59),
                matching: find.byType(MediaTranscriptGlyph),
              ),
            );
            await eachFrame(tester, rig, '$name, closing');
            expect(linesOf(tester, rig), isEmpty);
            await rig.leave();
          }
        });
      }

      testWidgets('$of: whatever the last line is long, at rest', (
        tester,
      ) async {
        final (rig, speech) = await pump(tester, kind: kind, isOwn: isOwn);
        await ask(tester, rig);
        for (var length = 1; length < 60; length++) {
          await hear(tester, speech, 'i' * length, isFinal: false);
          await rig.settle(12);
          whole(tester, rig, '$length letters');
        }
        await rig.leave();
      });

      testWidgets('$of: more of the words comes, and the time stays clear', (
        tester,
      ) async {
        final (rig, speech) = await pump(tester, kind: kind, isOwn: isOwn);
        await ask(tester, rig);
        final words = texts['a long last line']!.split(' ');
        for (var count = 2; count < words.length; count += 3) {
          await hear(
            tester,
            speech,
            words.take(count).join(' '),
            isFinal: false,
          );
          // The next comes while the row still grows by the one before.
          for (var i = 0; i < 6; i++) {
            await tester.pump(i == 0 ? Duration.zero : step);
            apart(tester, rig, '$count words, frame $i');
          }
        }
        await hear(tester, speech, words.join(' '));
        await eachFrame(tester, rig, 'all of them');
        await rig.leave();
      });

      testWidgets('$of: edited, with reactions and with a caption', (
        tester,
      ) async {
        for (final (name, edited, reactions, caption) in [
          ('edited', true, false, ''),
          ('reactions', false, true, ''),
          ('a caption', false, false, 'From the pier'),
        ]) {
          for (final length in ['a short last line', 'a long last line']) {
            final (rig, speech) = await pump(
              tester,
              kind: kind,
              isOwn: isOwn,
              edited: edited,
              reactions: reactions,
              caption: caption,
            );
            await ask(tester, rig);
            await hear(tester, speech, texts[length]!);
            await eachFrame(tester, rig, '$name, $length');
            expect(linesOf(tester, rig), isNotEmpty);
            await rig.leave();
          }
        }
      });
    }
  }
}
