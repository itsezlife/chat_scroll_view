/// The viewer's origins in the chat: each page's cell as the flight leaves
/// and lands on it, its rectangle, each corner and how it fits its picture.
///
/// **Seam:** `ChatMediaOrigins.originOf` over a mounted `MessageMediaView`
/// in a `MessageMediaStateScope`, drawn zoomed as the surface behind an open
/// viewer is.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart';

import 'chat_media_support.dart';

void main() {
  late ContentAssetScope scope;
  late MessageMediaState state;

  setUp(() {
    scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    state = MessageMediaState();
    addTearDown(scope.dispose);
    addTearDown(state.dispose);
  });

  ChatMediaEntry entryOf(MediaItem item) => ChatMediaEntry(
    messageId: 1,
    item: item,
    sender: 'Ada',
    date: DateTime(2026),
  );

  testWidgets('each tile of an album is an origin with its own corners and '
      'the place it is drawn at, zoomed with the surface', (tester) async {
    const policy = MessageMediaPolicy.android();
    final items = [photo('a'), photo('b'), photo('c')];
    final strings = ChromeStringsPresets.english;
    final layout = policy.layout(
      MediaLayoutInput(
        text: MediaLayoutText(
          style: const TextStyle(),
          scaler: TextScaler.noScaling,
          strings: strings.media,
        ),
        items: items,
        availableWidth: 300,
        displaySize: const Size(400, 640),
      ),
    );
    const zoom = 1.1;
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: strings,
        child: ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ContentAssetProvider(
              scope: scope,
              child: MessageMediaStateScope(
                state: state,
                child: Transform.scale(
                  scale: zoom,
                  child: Center(
                    child: MessageMediaView(
                      layout: layout,
                      items: items,
                      policy: policy,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final gallery = ChatMediaGallery(
      chatId: 'chat-1',
      anchor: entryOf(items.first),
      message: [for (final item in items) entryOf(item)],
    );
    addTearDown(gallery.dispose);
    final origins = ChatMediaOrigins(gallery: gallery, state: state);

    final cells = layout.cells.toList();
    // Mixed corners: round where a tile meets the bubble, square where
    // tiles meet.
    expect({for (final cell in cells) cell.radii}, hasLength(3));
    for (final cell in cells) {
      final index = items.indexWhere((item) => item.id == cell.itemId);
      final origin = origins.originOf(index)!;
      expect(origin.rect, tester.getRect(find.byKey(ValueKey(cell.itemId))));
      final radii = cell.radii;
      expect(origin.radius.topLeft.x, closeTo(radii.topLeft * zoom, 1e-9));
      expect(origin.radius.topRight.x, closeTo(radii.topRight * zoom, 1e-9));
      expect(
        origin.radius.bottomLeft.x,
        closeTo(radii.bottomLeft * zoom, 1e-9),
      );
      expect(
        origin.radius.bottomRight.x,
        closeTo(radii.bottomRight * zoom, 1e-9),
      );
      expect(origin.fit, BoxFit.cover);
    }
  });

  testWidgets('each origin is cut to the visible band of the chat, read as the '
      'viewer asks: the flight shows only where the chat shows its cell', (
    tester,
  ) async {
    const policy = MessageMediaPolicy.android();
    final items = [photo('a'), photo('b')];
    final strings = ChromeStringsPresets.english;
    final layout = policy.layout(
      MediaLayoutInput(
        text: MediaLayoutText(
          style: const TextStyle(),
          scaler: TextScaler.noScaling,
          strings: strings.media,
        ),
        items: items,
        availableWidth: 300,
        displaySize: const Size(400, 640),
      ),
    );
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: strings,
        child: ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ContentAssetProvider(
              scope: scope,
              child: MessageMediaStateScope(
                state: state,
                child: Center(
                  child: MessageMediaView(
                    layout: layout,
                    items: items,
                    policy: policy,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final gallery = ChatMediaGallery(
      chatId: 'chat-1',
      anchor: entryOf(items.first),
      message: [for (final item in items) entryOf(item)],
    );
    addTearDown(gallery.dispose);
    var band = const Rect.fromLTRB(0, 80, 800, 500);
    final origins = ChatMediaOrigins(
      gallery: gallery,
      state: state,
      visibleBand: () => band,
    );
    expect(origins.originOf(0)!.clip, band);
    // The composer grew: the next frame's read has the new band.
    band = const Rect.fromLTRB(0, 80, 800, 420);
    expect(origins.originOf(1)!.clip, band);
    // Without a band nothing cuts the flight.
    expect(
      ChatMediaOrigins(gallery: gallery, state: state).originOf(0)!.clip,
      isNull,
    );
  });
}
