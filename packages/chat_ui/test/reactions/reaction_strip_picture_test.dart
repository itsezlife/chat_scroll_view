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
}
