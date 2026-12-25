import 'package:flutter/services.dart';

/// The VM hook: the bytes of the asset at [path], from the bundle.
///
/// The bytes and not the bundle's text: a text this large the bundle decodes
/// on an isolate of its own, and keeps in a cache that a comments source with
/// its own bounded one has no use for.
Future<Uint8List> $loadAssetBytes(String path) async =>
    Uint8List.sublistView(await rootBundle.load(path));
