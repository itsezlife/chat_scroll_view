import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The family the stock glyphs name: a host's bundle registers the
/// package's font under it.
const String lucideFamily = 'packages/chrome_foundation/Lucide';

/// Registers the bundled Lucide font for drawing under [lucideFamily].
///
/// A package's own test bundle registers its fonts unprefixed (`Lucide`),
/// as the root app's; a host's bundle prefixes them with the package. The
/// glyphs name the prefixed family, as a host draws them.
Future<void> loadLucideFont() async {
  final bytes = File('fonts/lucide.ttf').readAsBytesSync();
  await (FontLoader(
    lucideFamily,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

/// The test bundle as a host's: its font manifest names the Lucide family
/// with the package prefix, so morphnext, which reads fonts by the
/// manifest, finds the stock glyphs as it does in a host.
final class LucideHostBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final text = await rootBundle.loadString(key, cache: cache);
    if (key != 'FontManifest.json') return text;
    final families = (jsonDecode(text) as List).cast<Map<String, Object?>>();
    return jsonEncode([
      for (final family in families)
        if (family['family'] == 'Lucide')
          {...family, 'family': lucideFamily}
        else
          family,
    ]);
  }
}

/// [child] under [bundle].
///
/// morphnext keeps what it read per bundle, as futures: a test that reads
/// fonts passes a bundle of its own, or it awaits futures made in an earlier
/// test's zone, which never complete in its own.
Widget withLucideHostBundle(Widget child, LucideHostBundle bundle) =>
    DefaultAssetBundle(bundle: bundle, child: child);
