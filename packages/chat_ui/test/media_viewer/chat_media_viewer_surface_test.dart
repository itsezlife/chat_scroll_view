/// The viewer as a surface of the host's: its page reports its bottom
/// controls as the surface's bottom bar, so a notice the host lays over the
/// viewer stands above the strip and the video's bar.
///
/// **Seam:** `ChatMediaViewer.open` under a `ChromeSurfaceLayer` that keeps
/// the `ChromeSurface` of each page, over an `AssetCacheProvider` with a
/// `FakeAssetProducer`.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeAssetProducer;
import 'package:mpx_ui/mpx_ui.dart';

import 'chat_media_support.dart';

void main() {
  testWidgets('the strip of an album is the surface\'s bottom bar while the '
      'controls show; the bar goes with the viewer', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cache = AssetCacheScope(producer: FakeAssetProducer());
    addTearDown(cache.dispose);
    final surfaces = <ChromeSurface>[];
    late BuildContext context;
    await tester.pumpWidget(
      ChromeSurfaceLayer(
        builder: (context, surface, child) {
          if (!surfaces.contains(surface)) surfaces.add(surface);
          return child;
        },
        child: MaterialApp(
          builder: (context, child) => ChromeThemeScope(
            palette: const ChromePalette.dark(),
            child: child!,
          ),
          home: AssetCacheProvider(
            scope: cache,
            child: Builder(
              builder: (c) {
                context = c;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    final items = [photo('1.0'), photo('1.1')];
    final entries = [
      for (final item in items)
        ChatMediaEntry(
          messageId: 1,
          item: item,
          sender: 'Ada',
          date: DateTime(2026),
        ),
    ];
    unawaited(
      ChatMediaViewer.open(
        context,
        MediaViewerRequest(
          messageId: 1,
          items: [for (final item in items) item.id],
          index: 0,
          originRect: const Rect.fromLTWH(10, 10, 100, 100),
          rectOf: (_) => null,
        ),
        items,
        chat: ChatMediaViewerContext(
          chatId: 'chat-1',
          entriesOf: (_) => entries,
        ),
      ),
    );
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final viewer = tester.widget<MediaViewer>(find.byType(MediaViewer));
    final surface = surfaces.single;
    final strip = viewer.policy!.chrome.stripHeight;
    expect(surface.bars.value.bottom, strip);
    expect(
      surface.bars.value.bottom,
      800 -
          tester.getTopLeft(find.byKey(const ValueKey('mpx-viewer-strip'))).dy,
    );

    unawaited(tester.state<MediaViewerState>(find.byType(MediaViewer)).close());
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(MediaViewer), findsNothing);
  });
}
