/// Which of a message's items a slot has, for its layout.
///
/// **Seam:** a mounted `MediaPlayingBuilder` over `FakeMediaItemPlayback`.
library;

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';

void main() {
  testWidgets('it builds again as an item comes to a slot or leaves it, and '
      'for no tick and no pause', (tester) async {
    final playback = FakeMediaItemPlayback();
    addTearDown(playback.dispose);
    final built = <Set<MediaItemId>>[];
    const id = MediaItemId('round');
    Widget at(List<MediaItem> items) => MediaItemPlaybackScope(
      playback: playback,
      child: MediaPlayingBuilder(
        items: items,
        builder: (context, playing) {
          built.add(playing);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(at([MediaItemFixtures.round()]));
    expect(built, [<MediaItemId>{}]);
    playback.toggle(id);
    await tester.pump();
    playback.tick(const Duration(seconds: 1));
    await tester.pump();
    playback.toggle(id);
    await tester.pump();
    expect(built, [
      <MediaItemId>{},
      {id},
    ]);
    playback.put(id, const MediaPlaybackState.idle());
    await tester.pump();
    expect(built.last, isEmpty);
    // An item that is no more the message's is not heard.
    await tester.pumpWidget(at([MediaItemFixtures.round(id: 'other')]));
    final builds = built.length;
    playback.toggle(id);
    await tester.pump();
    expect(built.length, builds);
    await tester.pumpWidget(const SizedBox());
    playback.toggle(const MediaItemId('other'));
  });

  testWidgets('without a scope nothing plays', (tester) async {
    Set<MediaItemId>? playing;
    await tester.pumpWidget(
      MediaPlayingBuilder(
        items: [MediaItemFixtures.round()],
        builder: (context, value) {
          playing = value;
          return const SizedBox();
        },
      ),
    );
    expect(playing, isEmpty);
  });
}
