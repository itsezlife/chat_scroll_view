import 'dart:async';

import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_places.dart';
import 'package:chat_ui/src/floating/floating_media_places_codec.dart';
import 'package:content_model/content_model.dart'
    show KeyValueStore, LatestMap, WriteBehindRecord;

/// [FloatingMediaPlaces] in the host's [KeyValueStore].
///
/// It answers from memory at once: until [load] has read the record no place
/// is known, and one kept meanwhile wins over it. Writes go behind
/// ([WriteBehindRecord]).
final class FloatingMediaPlacesStore implements FloatingMediaPlaces {
  /// Places not read yet, of what is under [namespace], which is this store's
  /// alone; [load] reads them. At most [maxPlaces] are kept: the one kept
  /// longest ago makes room.
  FloatingMediaPlacesStore({required String namespace, int maxPlaces = 16})
    : _places = LatestMap(limit: maxPlaces) {
    _record = WriteBehindRecord(
      namespace: namespace,
      key: 'places',
      version: 1,
      codec: const FloatingMediaPlacesCodec(),
      current: () => Map.fromEntries(_places.entries),
      merge: (kept) => _places.addOlder(kept.entries),
    );
  }

  late final WriteBehindRecord<Map<FloatingMediaPlaceKey, FloatingMediaPlace>>
  _record;
  final LatestMap<FloatingMediaPlaceKey, FloatingMediaPlace> _places;

  /// Reads what [storage] has, and keeps there from now on. Never fails.
  Future<void> load(KeyValueStore storage) => _record.load(storage);

  @override
  FloatingMediaPlace? placeOf(FloatingMediaPlaceKey key) => _places[key];

  @override
  void keepPlace(FloatingMediaPlaceKey key, FloatingMediaPlace place) {
    _places.keep(key, place);
    unawaited(_record.changed());
  }
}
