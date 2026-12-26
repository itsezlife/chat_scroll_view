/// What the user's own recordings are, over a restart.
///
/// **Seam:** `SentRecordings` over a key-value store.
library;

import 'package:chat_scroll_view_example/src/feature/audio/data/sent_recordings.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MediaItem item(
    String key, {
    AudioDetails? audio,
    MediaLifetime lifetime = MediaLifetime.none,
  }) => MediaItem(
    id: MediaItemId('of $key'),
    kind: MediaItemKind.voice,
    descriptor: ContentDescriptor(key: ContentKey.document(key)),
    audio: audio,
    lifetime: lifetime,
  );
  final loud = AudioDetails.voice(Waveform.fromPeaks(const [1, 20, 31]));

  test('an item of a sent message gets its waveform and its lifetime back, at '
      'the next launch too', () async {
    final storage = FakeKeyValueStore();
    final sent = SentRecordings();
    await sent.load(storage);
    sent.keep(item('a', audio: loud, lifetime: MediaLifetime.once));
    expect(sent.described([item('a')]).single.audio, loud);
    await pumpEventQueue();

    final again = SentRecordings();
    final plain = [item('a'), item('b')];
    expect(again.described(plain), same(plain));
    await again.load(storage);
    final [a, b] = again.described(plain);
    expect(a.audio, loud);
    expect(a.lifetime, MediaLifetime.once);
    expect(b, same(plain.last));
  });

  test('the same item is answered for the same item', () async {
    final sent = SentRecordings()..keep(item('a', audio: loud));
    final plain = item('a');
    expect(
      sent.described([plain]).single,
      same(sent.described([plain]).single),
    );
  });

  test('the oldest are forgotten, not kept without end', () async {
    final storage = FakeKeyValueStore();
    final sent = SentRecordings();
    await sent.load(storage);
    for (var i = 0; i <= SentRecordings.limit; i++) {
      sent.keep(item('$i', audio: loud));
    }
    await pumpEventQueue();

    final again = SentRecordings();
    await again.load(storage);
    expect(again.described([item('0')]).single.audio, isNull);
    expect(
      again.described([item('${SentRecordings.limit}')]).single.audio,
      loud,
    );
  });
}
