import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_places.dart';

/// A [FloatingMediaPlaces] that forgets with the test.
final class FakeFloatingMediaPlaces implements FloatingMediaPlaces {
  /// What is kept.
  final Map<FloatingMediaPlaceKey, FloatingMediaPlace> kept = {};

  @override
  FloatingMediaPlace? placeOf(FloatingMediaPlaceKey key) => kept[key];

  @override
  void keepPlace(FloatingMediaPlaceKey key, FloatingMediaPlace place) =>
      kept[key] = place;
}
