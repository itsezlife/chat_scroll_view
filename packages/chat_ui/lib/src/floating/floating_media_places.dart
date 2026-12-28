import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:flutter/painting.dart' show Size;

/// What a kept place belongs to: the kind of float, and the window it was
/// given in, or [window] null for windows of any size.
typedef FloatingMediaPlaceKey = ({String slot, Size? window});

/// Where the places the user gave floating pictures are kept over a restart.
/// What is kept is answered with at once.
///
/// Fake: `FakeFloatingMediaPlaces`, contract: `FloatingMediaPlacesContract`, in
/// `testing.dart`.
abstract interface class FloatingMediaPlaces {
  /// The kept place, or null.
  FloatingMediaPlace? placeOf(FloatingMediaPlaceKey key);

  /// Keeps [place].
  void keepPlace(FloatingMediaPlaceKey key, FloatingMediaPlace place);
}
