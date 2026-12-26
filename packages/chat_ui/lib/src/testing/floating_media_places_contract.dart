import 'dart:async';
import 'dart:ui' show Size;

import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_places.dart';
import 'package:flutter_test/flutter_test.dart';

/// The behaviour every [FloatingMediaPlaces] must have, as a test suite to run
/// against an implementation.
abstract final class FloatingMediaPlacesContract {
  /// Runs the [FloatingMediaPlaces] contract against the empty places [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<FloatingMediaPlaces> Function() create) {
    group('FloatingMediaPlaces contract', () {
      late FloatingMediaPlaces places;
      setUp(() async => places = await create());

      const FloatingMediaPlaceKey upright = (
        slot: 'round',
        window: Size(390, 844),
      );
      const side = FloatingMediaPlace.side(isRight: true, top: 72.5);
      const corner = FloatingMediaPlace.corner(
        isRight: false,
        isBottom: true,
        area: 'chat',
      );

      test('has none until one is kept', () {
        expect(places.placeOf(upright), isNull);
      });

      test('answers with what was kept at once, the last one', () {
        places.keepPlace(upright, side);
        expect(places.placeOf(upright), side);
        places.keepPlace(upright, corner);
        expect(places.placeOf(upright), corner);
      });

      test('keeps each float and each window apart', () {
        places.keepPlace(upright, side);
        expect(places.placeOf((slot: 'round', window: null)), isNull);
        expect(
          places.placeOf((slot: 'round', window: const Size(844, 390))),
          isNull,
        );
        expect(places.placeOf((slot: 'video', window: upright.window)), isNull);
        places.keepPlace((slot: 'round', window: null), corner);
        expect(places.placeOf(upright), side);
      });
    });
  }
}
