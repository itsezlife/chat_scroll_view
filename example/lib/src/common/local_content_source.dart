import 'package:mpx_core/mpx_core.dart';

/// Content the device holds outside the transfer engine's cache: the user's
/// own outgoing items (the file picked, the library asset, the capture), the
/// documents they sent, what the app bundles.
///
/// The engine lends only what it downloaded or uploaded into its cache, so a
/// save or an open of such content asked the engine, found nothing and
/// failed. Each holder of such content answers for its own keys here, and the
/// composition puts these sources before the engine
/// (`ChatSaveWiring.withLocal`): a message's local file first, its cache
/// after.
abstract interface class LocalContentSource {
  /// The whole content of [key] where this source holds it on the device: a
  /// file (released by the caller once read) or bytes; null for a key that
  /// is not this source's, or whose content is gone.
  Future<FetchedContent?> localContentOf(MediaKey key);
}
