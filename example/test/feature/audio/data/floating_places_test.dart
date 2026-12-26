/// Where the floating round video was left, read behind the first frame.
///
/// **Seam:** `FloatingPlaces` over a key-value store.
library;

import 'package:chat_scroll_view_example/src/feature/audio/data/floating_places.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const key = (slot: 'round', window: null);
  const other = (slot: 'other', window: null);
  const left = FloatingMediaPlace.side(isRight: false, top: 40);
  const right = FloatingMediaPlace.side(isRight: true, top: 80);

  test('a place comes back at the next launch, and one left before it was '
      'read wins', () async {
    final storage = FakeKeyValueStore();
    final before = FloatingPlaces();
    await before.load(storage);
    before
      ..keepPlace(key, left)
      ..keepPlace(other, left);
    await pumpEventQueue();

    final places = FloatingPlaces();
    expect(places.placeOf(key), isNull);
    places.keepPlace(other, right);
    expect(places.placeOf(other), right);
    await places.load(storage);

    expect(places.placeOf(key), left);
    expect(places.placeOf(other), right);
  });

  test('a storage that cannot be read leaves what this run kept', () async {
    final places = FloatingPlaces()..keepPlace(key, left);

    await places.load(FakeKeyValueStore()..failure = Exception('no storage'));

    expect(places.placeOf(key), left);
  });
}
