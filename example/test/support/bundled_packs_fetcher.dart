import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:content_assets/content_assets.dart';
import 'package:flutter/services.dart' show AssetBundle;
import 'package:mpx_core/mpx_core.dart';

/// The bytes of the bundled packs, for a pipeline a test builds itself: read
/// from the bundle at once, with no server in between.
final class BundledPacksFetcher implements ContentFetcher {
  const BundledPacksFetcher._(this._bundle);

  /// Reads every pack's files from [bundle].
  static ContentFetcher of(AssetBundle bundle) => BundledPacksFetcher._(bundle);

  final AssetBundle _bundle;

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    final item = switch (request.descriptor.key.contentKey) {
      final key? when request.part == FetchPart.content => BundledPacks.of(key),
      _ => null,
    };
    if (item == null) {
      throw FetchFailure.permanent('no file of ${request.descriptor.key}');
    }
    final data = await _bundle.load(item.assetPath);
    return FetchedContent.bytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  @override
  bool needsDownload(MediaKey key) => false;
}
