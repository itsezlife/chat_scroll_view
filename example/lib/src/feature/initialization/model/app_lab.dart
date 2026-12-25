import 'package:chat_scroll_view_example/src/feature/chat/model/debug_tools.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_pack_source.dart';
import 'package:content_model/content_model.dart' show CollectionSource;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:http_bytes_cache/http_bytes_cache.dart'
    show HttpBytesMiddleware;
import 'package:mpx/mpx.dart' show NetworkClass;

/// What the lab puts into the app: an implementation for each seam the
/// features read, and nothing the features know the lab by.
///
/// A build without the lab has [none]: every seam keeps its own default.
@immutable
final class AppLab {
  /// The lab's part of each seam; a null one leaves the feature as it ships.
  const AppLab({
    this.tuning = PlaybackTuning.standard,
    this.trace = MediaTrace.none,
    this.debugTools,
    this.overlay,
    this.onPreImeBack,
    this.giphyTransport,
    this.deviceNetwork,
    this.uploadMiddleware,
    this.bundledItems = const [],
    this.showcaseBodies = const [],
    this.firstGifs,
  });

  /// A build without the lab, or with every tool of it off.
  static const AppLab none = AppLab();

  /// The values playback runs with.
  final PlaybackTuning tuning;

  /// What watches the media path.
  final MediaTrace trace;

  /// The debug tools of an open chat.
  final DebugTools? debugTools;

  /// Wraps the app, above its navigator.
  final Widget Function(Widget app)? overlay;

  /// Told of each Back claimed before the soft keyboard.
  final VoidCallback? onPreImeBack;

  /// Wraps the client every Giphy request goes through.
  final http.Client Function(http.Client live)? giphyTransport;

  /// Stands between the device's network and what the app's connection, its
  /// server and the transfer engine read of it.
  final ValueListenable<NetworkClass> Function(
    ValueListenable<NetworkClass> device,
  )?
  deviceNetwork;

  /// Sees every request to the development upload server first.
  final HttpBytesMiddleware? uploadMiddleware;

  /// Content of the app bundle the asset pipeline knows beside the bundled
  /// packs.
  final List<BundledItem> bundledItems;

  /// Message bodies the showcase chat shows among its own clips.
  final List<String> showcaseBodies;

  /// Makes what the panel's GIF page lists first.
  final CollectionSource Function()? firstGifs;
}
