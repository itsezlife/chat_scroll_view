import 'package:flutter/services.dart';

/// The VM hook: the text asset at [path], from the bundle.
///
/// Read past the bundle's string cache, as the web hook reads past the
/// browser's: the comments source keeps its own bounded cache of parsed
/// chunks, so the bundle would only hold every raw chunk for the app's life.
/// A cached read is also one shared future per path, and a text this large is
/// decoded on another isolate; a read started in a zone that never delivers
/// the decode (a widget test's fake async) would leave that path's future
/// pending for every later reader.
Future<String> $loadAssetText(String path) =>
    rootBundle.loadString(path, cache: false);
