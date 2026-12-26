import 'dart:developer' as dev;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;

/// Where the user left the floating round video, read without the first frame
/// waiting; what is left meanwhile wins over the device's copy.
final class FloatingPlaces implements FloatingMediaPlaces {
  /// Places not read yet; [load] reads them.
  FloatingPlaces();

  static const String _namespace = 'floating_media';

  FloatingMediaPlacesStore? _$store;
  final Map<FloatingMediaPlaceKey, FloatingMediaPlace> _$places = {};

  /// Reads what [storage] has. One that cannot be read leaves the places to
  /// this run.
  Future<void> load(KeyValueStore storage) async {
    try {
      final store = await FloatingMediaPlacesStore.load(
        storage,
        namespace: _namespace,
      );
      _$places
        ..forEach(store.keepPlace)
        ..clear();
      _$store = store;
    } on Exception catch (error, stackTrace) {
      dev.log(
        'The places of the floating media were not read',
        name: 'floating_media',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  FloatingMediaPlace? placeOf(FloatingMediaPlaceKey key) =>
      _$store?.placeOf(key) ?? _$places[key];

  @override
  void keepPlace(FloatingMediaPlaceKey key, FloatingMediaPlace place) =>
      switch (_$store) {
        final store? => store.keepPlace(key, place),
        null => _$places[key] = place,
      };
}
