/// A chip's picture as its reaction is chosen.
///
/// **Seams:** [ReactionActivationMotion] as numbers, and
/// [ReactionActivatedPicture] over a producer the test drives, told by a real
/// [ReactionFlight].
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ReactionChipPolicy;
import 'package:chat_ui/chat_ui.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'reaction_support.dart';

const _activate = ContentKey.document('activate');
const _message = 7;

void main() {
  test('the picture swells to 1.45, dips and rests within 600 ms; content '
      'with a margin of its own takes twice the box', () {
    const swell = ReactionActivationMotion.swell();
    double at(int ms) => swell.scaleAt(Duration(milliseconds: ms));
    expect(at(0), 1);
    expect(at(130), 1.45);
    expect(at(300), closeTo(1.45, 0.001));
    expect(at(480), closeTo(0.85, 0.001));
    expect(at(600), 1);
    expect(at(5000), 1);
    expect(swell.duration, const Duration(milliseconds: 600));

    const framed = ReactionActivationMotion.framed();
    expect(framed.scaleAt(Duration.zero), 2);
    expect(framed.scaleAt(const Duration(seconds: 1)), 2);
    // Drawn to its edges, it rests as large as the still picture.
    const edged = ReactionActivationMotion.framed(artwork: 0.5);
    expect(edged.scaleAt(Duration.zero), 1);
    expect(edged.largest, 1);

    const style = ReactionStyle();
    expect(style.activationOf(const ReactionChipPolicy.mobile()), swell);
    expect(style.activationOf(const ReactionChipPolicy.desktop()), swell);
  });

  late FakeAssetProducer producer;
  late ReactionFlight flight;

  final played = find.byKey(ReactionActivatedPictureKeys.played);

  double stillShown(WidgetTester tester) => tester
      .widget<Opacity>(
        find
            .ancestor(
              of: find.byType(ReactionPicture),
              matching: find.byType(Opacity),
            )
            .first,
      )
      .opacity;

  Future<void> show(
    WidgetTester tester, {
    ContentKey? activate = _activate,
    Reaction reaction = fire,
  }) async {
    producer = FakeAssetProducer();
    final scope = ContentAssetScope.withMedia(producer: producer);
    addTearDown(scope.dispose);
    final set = FakeReactionSet(
      const [fire],
      content: {
        (fire, ReactionRole.still): const ContentKey.document('still'),
        (fire, ReactionRole.activate): ?activate,
      },
    );
    flight = ReactionFlight(set: set);
    final target = ReactionFlightTarget(
      message: _message,
      reaction: reaction,
      picture: () => const Rect.fromLTWH(0, 0, 20, 20),
      mine: true,
    );
    flight.attach(target);
    await tester.pumpWidget(
      reactionHost(
        ContentAssetProvider(
          scope: scope,
          child: SizedBox.square(
            dimension: 20,
            child: ReactionActivatedPicture(
              reaction: reaction,
              set: set,
              extent: 20,
              motion: const ReactionActivationMotion.swell(),
              target: target,
            ),
          ),
        ),
      ),
    );
  }

  int asked() => producer.attempts
      .where((attempt) => attempt.request.key == _activate.mediaKey)
      .length;

  testWidgets('plays once over the still picture, which shows until there is '
      'a frame and again after', (tester) async {
    await show(tester);
    expect(asked(), 0);

    for (var i = 0; i < 3; i++) {
      flight.start(_message, fire);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(asked(), 1, reason: 'a burst plays one');
    expect(played, findsNothing);
    expect(stillShown(tester), 1);

    producer.last.advance(
      AssetStage.full,
      tier: AssetTier.animated,
      frames: const [Duration(milliseconds: 400), Duration(milliseconds: 400)],
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(played, findsOneWidget);
    expect(stillShown(tester), 0);
    // Whatever moment the content was left at before.
    expect(producer.last.paintables.last.rewinds, 1);

    for (var ms = 0; ms < 900; ms += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(stillShown(tester), 1, reason: 'the played one fades over it');
    for (var ms = 0; ms < 300; ms += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(played, findsNothing);
    flight.dispose();
  });

  testWidgets('without content the still picture swells', (tester) async {
    await show(tester, activate: null);
    final rest = tester.getSize(find.byType(ReactionPicture)).width;
    double width() => tester.getRect(find.byType(ReactionPicture)).width;
    flight.start(_message, fire);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 200));
    expect(width(), closeTo(rest * 1.45, 0.5));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 16));
    expect(width(), rest);
    flight.dispose();
  });

  testWidgets('a custom one, which plays all the time, does no more', (
    tester,
  ) async {
    await show(tester, reaction: custom);
    final before = producer.attempts.length;
    flight.start(_message, custom);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(producer.attempts.length, before);
    expect(played, findsNothing);
    flight.dispose();
  });
}
