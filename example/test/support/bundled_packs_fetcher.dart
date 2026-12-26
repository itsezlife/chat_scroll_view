import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundle_fetcher.dart';
import 'package:flutter/services.dart' show AssetBundle;
import 'package:mpx_core/mpx_core.dart' show ContentFetcher;

/// The bytes of the bundled packs, for a pipeline a test builds itself.
abstract final class BundledPacksFetcher {
  /// Reads every pack's files from [bundle].
  static ContentFetcher of(AssetBundle bundle) =>
      BundleFetcher(bundle, pathOf: (key) => BundledPacks.of(key)?.assetPath);
}
