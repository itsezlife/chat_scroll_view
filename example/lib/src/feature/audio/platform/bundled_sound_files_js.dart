import 'package:flutter/services.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx_player/mpx_player.dart';

/// The asset at [assetPath], which the page's own server has.
Future<PlayerSource> $bundledSource(
  String assetPath, {
  required String mimeType,
  required AssetBundle bundle,
  String? folder,
}) async => PlayerSource(
  RangedRequest(
    url: Uri.base.resolve('assets/$assetPath'),
    cacheKey: BytesCacheKey('bundled:$assetPath'),
  ),
  mimeType: mimeType,
);
