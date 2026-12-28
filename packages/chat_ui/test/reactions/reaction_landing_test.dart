/// The hand-over of a reaction's picture from its flight to its chip: one
/// picture, at one place and one moment of its animation.
///
/// **Seams:** [ReactionFlightPolicy.frameAt] against
/// [ReactionActivationMotion.frameAt] as numbers; then a real
/// [ReactionFlight] over real chips and a producer the test drives.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'reaction_support.dart';

const _slot = Rect.fromLTWH(200, 300, 36, 36);
const _message = 7;

void main() {
  // The picture of a set's emoji, and of a custom one.
  for (final picture in const [
    Rect.fromLTWH(28, 404, 20, 20),
    Rect.fromLTWH(26, 402, 24, 24),
  ]) {
    for (final (family, policy) in const [
      ('a phone', ReactionFlightPolicy.mobile()),
      ('a desktop', ReactionFlightPolicy.desktop()),
    ]) {
      for (final (name, motion, margin) in const [
        ('swell', ReactionActivationMotion.swell(), 1.0),
        ('framed, edged', ReactionActivationMotion.framed(artwork: 0.5), 1.0),
        // The content's own margin is half its box.
        ('framed, with a margin', ReactionActivationMotion.framed(), 0.5),
      ]) {
        test("$family's flight ends where the chip's picture ${picture.width} "
            'wide is and starts to play: $name', () {
          expect(policy.pictureAt(_slot, picture, 0), _slot);
          expect(policy.pictureAt(_slot, picture, 1), picture);

          final waiting = motion.frameAt(picture);
          expect(waiting.still, picture);
          expect(waiting.stillOpacity, 1);
          expect(waiting.played, isNull);

          final first = motion.frameAt(picture, elapsed: Duration.zero);
          expect(first.played!.center, picture.center);
          expect(first.played!.width * margin, picture.width);
          expect(first.playedOpacity, 1);
          expect(first.stillOpacity, 0);

          final bare = motion.frameAt(
            picture,
            elapsed: Duration.zero,
            hasContent: false,
          );
          expect(bare.still, picture);
        });
      }
    }
  }

  test('what played fades over the still one in 200 ms', () {
    const picture = Rect.fromLTWH(0, 0, 20, 20);
    const motion = ReactionActivationMotion.swell();
    for (final (ms, opacity) in [(0, 1.0), (50, 0.75), (200, 0.0)]) {
      final frame = motion.frameAt(
        picture,
        elapsed: const Duration(seconds: 1),
        fading: Duration(milliseconds: ms),
      );
      expect(frame.stillOpacity, 1);
      expect(frame.played, picture);
      expect(frame.playedOpacity, closeTo(opacity, 1e-9));
    }
  });

  for (final (name, count) in [('a new', 1), ('an earlier', 3)]) {
    testWidgets(
      'a custom emoji goes on in $name chip from the frame it landed with',
      (tester) async {
        final producer = FakeAssetProducer();
        final scope = ContentAssetScope.withMedia(producer: producer);
        addTearDown(scope.dispose);
        final flight = ReactionFlight(set: reactionSet);
        final reactions = ValueNotifier(
          MessageReactions([
            if (count > 1) ReactionCount(custom, count: count - 1),
          ]),
        );
        addTearDown(reactions.dispose);
        void load() {
          for (final attempt in producer.attempts) {
            if (attempt.isCancelled || attempt.paintables.isNotEmpty) continue;
            attempt.advance(
              AssetStage.full,
              tier: AssetTier.animated,
              frames: List.filled(100, const Duration(milliseconds: 50)),
            );
          }
        }

        await tester.pumpWidget(
          reactionHost(
            ContentAssetProvider(
              scope: scope,
              child: ReactionFlightOverlay(
                flight: flight,
                child: ValueListenableBuilder(
                  valueListenable: reactions,
                  builder: (context, reactions, _) => ReactionChips(
                    reactions: reactions,
                    set: reactionSet,
                    kind: ChatKind.group,
                    message: ReactionMessageKind.text,
                    own: false,
                    personBuilder: personDisc,
                    flight: flight,
                    messageId: _message,
                  ),
                ),
              ),
            ),
          ),
        );
        load();
        await tester.pump();
        // The chip's own copy is somewhere in its animation by then.
        await tester.pump(const Duration(milliseconds: 330));

        reactions.value = MessageReactions([
          ReactionCount(custom, count: count, chosenOrder: 0),
        ]);
        flight.start(_message, custom, origin: _slot);
        await tester.pump();
        load();
        for (var ms = 0; ms < 300; ms += 20) {
          await tester.pump(const Duration(milliseconds: 20));
        }

        final flown = tester.widget<ContentAssetView>(
          find.descendant(
            of: find.byType(Flow),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is ContentAssetView && widget.preset.profile.animate,
            ),
          ),
        );
        final landing = flight.runs.value.single;
        expect(landing.picture, isNotNull);

        final asked = producer.attempts.length;
        final playing = producer.attempts
            .where(
              (attempt) =>
                  attempt.request.key == flown.content.mediaKey &&
                  attempt.request.spec == flown.preset.spec,
            )
            .single
            .paintables
            .single;
        var before = Duration.zero;
        while (landing.picture != null) {
          before = playing.playbackPosition!;
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(before, greaterThan(const Duration(milliseconds: 200)));

        final inChip = find.descendant(
          of: chip(custom),
          matching: find.byType(ContentAssetView),
        );
        final view = tester.widget<ContentAssetView>(inChip);
        expect(view.content, flown.content);
        expect(
          view.preset,
          flown.preset,
          reason: 'one decoded animation, so one moment of it',
        );
        expect(producer.attempts.length, asked, reason: 'nothing to wait for');
        // One frame on; a small picture steps every second one, so its last
        // step on the way may be a frame old.
        expect(
          (playing.playbackPosition! - before).inMilliseconds,
          inInclusiveRange(20, 40),
          reason: 'on from the same moment, not again',
        );
        expect(playing.rewinds, 0);
        // At its place, whole, in the frame of the landing.
        expect(tester.getSize(inChip), const Size.square(24));
        await tester.pumpWidget(const SizedBox());
        flight.dispose();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }
}
