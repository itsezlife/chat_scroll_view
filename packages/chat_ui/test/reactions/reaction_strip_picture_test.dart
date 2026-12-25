/// A strip slot's picture by the set's content roles.
///
/// **Seam:** [ReactionStripPicture] over a content scope whose producer the
/// test drives; observed through what the producer is asked for and whether
/// the still picture is on screen.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'reaction_support.dart';

const _appear = ContentKey.document('appear');
const _idle = ContentKey.document('idle');

void main() {
  late FakeAssetProducer producer;

  Future<void> show(
    WidgetTester tester, {
    ContentKey? appear = _appear,
    bool still = false,
  }) async {
    producer = FakeAssetProducer();
    final scope = ContentAssetScope.withMedia(producer: producer);
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      reactionHost(
        MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: ContentAssetProvider(
            scope: scope,
            child: ReactionStripPicture(
              reaction: fire,
              set: FakeReactionSet(
                const [fire],
                content: {
                  (fire, ReactionRole.appear): ?appear,
                  (fire, ReactionRole.idle): _idle,
                },
              ),
              extent: 34,
            ),
          ),
        ),
      ),
    );
  }

  List<MediaKey> asked() => [
    for (final attempt in producer.attempts) attempt.request.key,
  ];

  void arrives(FakeAssetAttempt attempt) => attempt.advance(
    AssetStage.full,
    tier: AssetTier.animated,
    frames: const [Duration(milliseconds: 40), Duration(milliseconds: 40)],
  );

  Future<void> hover(WidgetTester tester) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(200, 200));
    await mouse.moveTo(tester.getCenter(find.byType(ReactionStripPicture)));
    await tester.pump();
  }

  testWidgets('comes in with its appearance, the still until it has a frame; '
      'a pointer plays the idle one after it', (tester) async {
    await show(tester);
    expect(find.byType(ReactionPicture), findsOneWidget);
    expect(asked(), [_appear.mediaKey]);

    arrives(producer.last);
    await tester.pump();
    expect(find.byType(ReactionPicture), findsNothing);

    // The appearance is on its way through: the pointer waits for no pass.
    await hover(tester);
    expect(asked(), [_appear.mediaKey]);
    await tester.pumpAndSettle();
    expect(find.byType(ReactionPicture), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pointer over one at rest plays its idle content', (
    tester,
  ) async {
    await show(tester, appear: null);
    expect(asked(), isEmpty);
    await hover(tester);
    expect(asked(), [_idle.mediaKey]);
    expect(find.byType(ReactionPicture), findsOneWidget);
    arrives(producer.last);
    await tester.pump();
    expect(find.byType(ReactionPicture), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('without motion it is the still picture', (tester) async {
    await show(tester, still: true);
    await hover(tester);
    expect(asked(), isEmpty);
    expect(find.byType(ReactionPicture), findsOneWidget);
  });

  for (final byPull in [false, true]) {
    testWidgets('the picker gives its picture back as it is: it goes on from '
        'its frame, ends its pass and rests on the first'
        '${byPull ? ', pulled open' : ''}', (tester) async {
      const frames = 7;
      const lasts = Duration(milliseconds: 90);
      final producer = FakeAssetProducer();
      final first = pickerReactions.first;
      void load() {
        for (final attempt in producer.attempts) {
          if (attempt.isCancelled || attempt.paintables.isNotEmpty) continue;
          attempt.advance(
            AssetStage.full,
            tier: AssetTier.animated,
            frames: List.filled(frames, lasts),
          );
        }
      }

      await openReactionPicker(
        tester,
        settle: false,
        byPull: byPull,
        producer: producer,
        set: FakeReactionSet(
          pickerReactions,
          content: {
            (first, ReactionRole.appear): _appear,
            (first, ReactionRole.idle): _idle,
          },
        ),
      );
      // Twice: the strip rests on the picker's content the second time.
      for (var round = 0; round < 2; round++) {
        for (var ms = 0; ms < 2000; ms += 20) {
          load();
          await tester.pump(const Duration(milliseconds: 20));
        }
        final played = producer.attempts.singleWhere(
          (attempt) => attempt.request.key == _idle.mediaKey,
        );
        final picture = played.paintables.single;
        final picker = find.byType(ReactionPicker);

        await tester.tapAt(const Offset(395, 795));
        var before = picture.frameShown;
        void goesOn(String when) {
          final now = picture.frameShown;
          expect((now - before) % frames, lessThanOrEqualTo(1), reason: when);
          before = now;
        }

        while (picker.evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 20));
          goesOn('on the way back');
        }
        expect(before, isNot(0), reason: 'the hand-over is inside a pass');
        expect(picture.isHolding, isFalse);
        expect(
          find.descendant(
            of: find.byType(ReactionStripPicture).first,
            matching: find.byType(ReactionPicture),
          ),
          findsNothing,
        );

        var rested = Duration.zero;
        while (!picture.isHolding) {
          await tester.pump(const Duration(milliseconds: 20));
          rested += const Duration(milliseconds: 20);
          goesOn('in the strip');
          expect(rested, lessThanOrEqualTo(lasts * frames));
        }
        expect(picture.frameShown, 0);
        expect(played.isCancelled, isFalse);
        expect(picture.rewinds, 0);
        // Nothing plays on.
        await tester.pumpAndSettle();
        expect(picture.frameShown, 0);
        if (round == 0) {
          await tester.tap(expandControl);
          await tester.pump();
        }
      }
    });
  }

  testWidgets('a custom emoji plays on and on, one playback in the strip, in '
      'the picker and in the strip again', (tester) async {
    const frames = 7;
    const lasts = Duration(milliseconds: 90);
    final producer = FakeAssetProducer()
      ..onProduce = (attempt) => attempt.advance(
        AssetStage.full,
        tier: AssetTier.animated,
        frames: List.filled(frames, lasts),
      );
    final picker = find.byType(ReactionPicker);
    await openReactionPicker(
      tester,
      settle: false,
      reactions: [custom, ...pickerReactions],
      producer: producer,
    );
    final picture = producer.attempts
        .singleWhere((attempt) => attempt.request.key == custom.key.mediaKey)
        .paintables
        .single;
    var before = picture.frameShown;
    var passes = 0;
    Future<void> plays(Duration time) async {
      for (var at = Duration.zero; at < time; at += lasts ~/ 4) {
        await tester.pump(lasts ~/ 4);
        final now = picture.frameShown;
        expect((now - before) % frames, lessThanOrEqualTo(1));
        if (now < before) passes++;
        before = now;
      }
    }

    await plays(const Duration(seconds: 2));
    expect(picker, findsOneWidget);
    expect(passes, greaterThan(1));
    await tester.tapAt(const Offset(395, 795));
    passes = 0;
    await plays(const Duration(seconds: 3));
    expect(picker, findsNothing);
    expect(passes, greaterThan(2), reason: 'it does not rest in the strip');
    expect(picture.isHolding, isFalse);
    expect(picture.rewinds + picture.restarts, 0);
  });

  testWidgets('every cell in view of a page of custom emoji plays', (
    tester,
  ) async {
    final producer = FakeAssetProducer()
      ..onProduce = (attempt) => attempt.advance(
        AssetStage.full,
        tier: AssetTier.animated,
        frames: List.filled(50, const Duration(milliseconds: 60)),
      );
    // Two of the pack are among the first reactions too.
    await openReactionPicker(
      tester,
      settle: false,
      reactions: [
        custom,
        const Reaction.custom(ContentKey.document('cat 2')),
        ...pickerReactions.take(6),
      ],
      packSize: 60,
      producer: producer,
    );
    await tester.pump(const Duration(seconds: 2));
    final cover = const ReactionPickerLayout.mobile().coverSize.ceil();
    final cells = [
      for (final attempt in producer.attempts)
        if (!attempt.isCancelled &&
            attempt.demand.priority == AssetPriority.visible &&
            // The pack's tab is a still.
            attempt.request.spec.pixelWidth != cover)
          ...attempt.paintables,
    ];
    expect(cells.length, greaterThanOrEqualTo(32));
    final before = [for (final cell in cells) cell.frameShown];
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    for (final (i, cell) in cells.indexed) {
      expect(cell.frameShown, isNot(before[i]), reason: cell.label);
    }
  });
}
