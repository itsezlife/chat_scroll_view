/// The places of floating pictures in the host's key-value store.
library;

import 'dart:ui' show Size;

import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_places.dart';
import 'package:chat_ui/src/floating/floating_media_places_store.dart';
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeKeyValueStore storage;
  setUp(() => storage = FakeKeyValueStore());

  Future<FloatingMediaPlacesStore> load({int maxPlaces = 16}) async {
    final store = FloatingMediaPlacesStore(
      namespace: 'float',
      maxPlaces: maxPlaces,
    );
    await store.load(storage);
    return store;
  }

  const FloatingMediaPlaceKey upright = (slot: 'round', window: Size(390, 844));
  const FloatingMediaPlaceKey any = (slot: 'round', window: null);
  const side = FloatingMediaPlace.side(isRight: true, top: 72.5);
  const corner = FloatingMediaPlace.corner(
    isRight: false,
    isBottom: true,
    area: 'chat',
  );

  FloatingMediaPlacesContract.run(load);
  group('the fake', () {
    FloatingMediaPlacesContract.run(FakeFloatingMediaPlaces.new);
  });

  test('places are there after a restart, kept in one write', () async {
    (await load())
      ..keepPlace(upright, side)
      ..keepPlace(any, corner);
    expect(storage.writeCount, 0);
    await pumpEventQueue();
    expect(storage.writeCount, 1);
    final next = await load();
    expect(next.placeOf(upright), side);
    expect(next.placeOf(any), corner);
    expect(next.placeOf((slot: 'video', window: null)), isNull);
  });

  test('a write that failed is made up for by the next', () async {
    final store = await load();
    storage.failure = Exception('full');
    store.keepPlace(upright, side);
    await pumpEventQueue();
    storage.failure = null;
    store.keepPlace(any, corner);
    await pumpEventQueue();
    expect((await load()).placeOf(upright), side);
  });

  test('one kept before the places are read wins over the kept one', () async {
    (await load())
      ..keepPlace(upright, side)
      ..keepPlace(any, side);
    await pumpEventQueue();
    final places = FloatingMediaPlacesStore(namespace: 'float');
    expect(places.placeOf(upright), isNull);
    places.keepPlace(any, corner);
    expect(places.placeOf(any), corner);
    await places.load(storage);
    expect(places.placeOf(upright), side);
    expect(places.placeOf(any), corner);
  });

  test('a storage that cannot be read leaves what this run kept', () async {
    final places = FloatingMediaPlacesStore(namespace: 'float')
      ..keepPlace(any, side);
    await places.load(storage..failure = Exception('no storage'));
    expect(places.placeOf(any), side);
  });

  test('a write that failed is told', () async {
    final store = await load();
    final events = RecordingDiagnostics.install();
    final failure = storage.failure = Exception('full');
    store.keepPlace(upright, side);
    await pumpEventQueue();
    expect([for (final event in events.events) event.error], [failure]);
  });

  test('the place kept longest ago makes room', () async {
    final store = await load(maxPlaces: 1)
      ..keepPlace(upright, side)
      ..keepPlace(any, corner);
    expect(store.placeOf(upright), isNull);
    expect(store.placeOf(any), corner);
  });

  test('a record it cannot read is as none', () async {
    for (final stored in const [
      StoredValue('not json', version: 1),
      StoredValue('[{"slot": 4}, 7, {"slot": "round"}]', version: 1),
      StoredValue(
        '[{"slot": "round", "right": true, "bottom": true}]',
        version: 99,
      ),
    ]) {
      await storage.write('float', 'places', stored);
      expect((await load()).placeOf(any), isNull);
    }
  });
}
