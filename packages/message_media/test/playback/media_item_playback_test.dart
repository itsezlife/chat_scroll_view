import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';

void main() {
  const item = MediaItemId('item');
  const other = MediaItemId('other');

  group('the fake keeps the contract:', () {
    for (final MapEntry(key: name, value: run)
        in MediaItemPlaybackContract.cases.entries) {
      test(name, () async {
        final playback = FakeMediaItemPlayback();
        addTearDown(playback.dispose);
        await run(
          MediaItemPlaybackHarness(
            playback: playback,
            item: item,
            other: other,
            settle: () {},
            tick: () => playback.tick(const Duration(seconds: 1)),
          ),
        );
      });
    }
  });

  test('a refused start leaves the item idle with its reason', () {
    final playback = FakeMediaItemPlayback()
      ..refuse(item, MediaPlaybackRefusal.callActive)
      ..toggle(item);
    addTearDown(playback.dispose);

    expect(
      playback.stateOf(item).value,
      const MediaPlaybackState.idle(refusal: MediaPlaybackRefusal.callActive),
    );
  });

  test('a state tells its share played and buffered', () {
    const state = MediaPlaybackState$Active(
      MediaPlaybackPhase.playing,
      position: Duration(seconds: 15),
      buffered: MediaTimeRange(Duration.zero, Duration(seconds: 45)),
    );
    const total = Duration(seconds: 60);

    expect(state.fractionOf(total), 0.25);
    expect(state.bufferedFractionOf(total), 0.75);
    expect(state.fractionOf(null), 0);
    expect(
      const MediaPlaybackState.idle(
        start: Duration(seconds: 30),
      ).fractionOf(total),
      0.5,
    );
  });

  testWidgets('a tick rebuilds only the row of the item that plays', (
    tester,
  ) async {
    final playback = FakeMediaItemPlayback()..toggle(item);
    addTearDown(playback.dispose);
    final builds = <MediaItemId, int>{};
    Widget row(MediaItemId id) => Builder(
      builder: (context) => ValueListenableBuilder(
        valueListenable: MediaItemPlaybackScope.maybeOf(context)!.stateOf(id),
        builder: (context, state, child) {
          builds.update(id, (count) => count + 1, ifAbsent: () => 1);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(
      MediaItemPlaybackScope(
        playback: playback,
        child: Column(children: [row(item), row(other)]),
      ),
    );

    playback.tick(const Duration(seconds: 1));
    await tester.pump();

    expect(builds, {item: 2, other: 1});
  });

  testWidgets('without a scope there is no playback', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (inner) {
          context = inner;
          return const SizedBox();
        },
      ),
    );
    expect(MediaItemPlaybackScope.maybeOf(context), isNull);
  });
}
