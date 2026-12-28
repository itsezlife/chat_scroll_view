import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:flutter/foundation.dart' show immutable;

/// What the app-level scopes provide from the app's own objects.
@immutable
final class AppChromeDependencies {
  /// The asset cache and how the glass is drawn.
  const AppChromeDependencies({
    required this.assets,
    required this.tuning,
    required this.glassLite,
  });

  /// The asset cache the content widgets look up.
  final ContentAssetScope assets;

  /// Its glass switches.
  final PlaybackTuning tuning;

  /// Whether the build draws the glass without its blur.
  final bool glassLite;
}
