import 'dart:async';

import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_places.dart';
import 'package:chat_ui/src/floating/floating_media_places_codec.dart';
import 'package:content_model/content_model.dart'
    show KeyValueStore, StoredValue;

/// [FloatingMediaPlaces] in the host's [KeyValueStore].
///
/// [load] reads it whole, and it answers from memory. Writes go behind, one
/// at a time; one that failed is made up for by the next.
final class FloatingMediaPlacesStore implements FloatingMediaPlaces {
  FloatingMediaPlacesStore._(
    this._storage,
    this._namespace,
    this._places,
    this.maxPlaces,
  );

  static const String _name = 'places';
  static const int _version = 1;
  static const FloatingMediaPlacesCodec _codec = FloatingMediaPlacesCodec();

  /// Reads what [storage] has under [namespace], which is this store's alone.
  /// A record it cannot read is as none. Fails when the storage does.
  static Future<FloatingMediaPlacesStore> load(
    KeyValueStore storage, {
    required String namespace,
    int maxPlaces = 16,
  }) async {
    final stored = await storage.read(namespace, _name);
    return FloatingMediaPlacesStore._(
      storage,
      namespace,
      stored?.version == _version ? _codec.decode(stored!.value) : {},
      maxPlaces,
    );
  }

  final KeyValueStore _storage;
  final String _namespace;
  final Map<FloatingMediaPlaceKey, FloatingMediaPlace> _places;

  /// The most places kept; the one kept longest ago makes room.
  final int maxPlaces;

  bool _isDirty = false;
  bool _isWriting = false;

  @override
  FloatingMediaPlace? placeOf(FloatingMediaPlaceKey key) => _places[key];

  @override
  void keepPlace(FloatingMediaPlaceKey key, FloatingMediaPlace place) {
    _places
      ..remove(key)
      ..[key] = place;
    if (_places.length > maxPlaces) _places.remove(_places.keys.first);
    _isDirty = true;
    if (_isWriting) return;
    _isWriting = true;
    scheduleMicrotask(_write);
  }

  Future<void> _write() async {
    while (_isDirty) {
      _isDirty = false;
      try {
        await _storage.write(
          _namespace,
          _name,
          StoredValue(_codec.encode(_places), version: _version),
        );
      } on Exception {
        // The memory has it all, and the next change writes it all.
      }
    }
    _isWriting = false;
  }
}
