/// The viewer opens at once on the item tapped, as the reference does: the
/// route is up on the tap's frame, with no wait for the chat's list, and
/// the item's neighbours and the list's count arrive in the background
/// without moving the item shown or starting its open again. The "N of M"
/// counter shows once the count is known.
///
/// **Seam:** `ChatMediaViewer.open` over a `FakeChatMediaHistory` (held,
/// then answering without counts, then with them) and a
/// `MessageMediaState`, under an `AssetCacheProvider` with a
/// `FakeAssetProducer`.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeAssetProducer;
import 'package:mpx_ui/mpx_ui.dart';

import 'chat_media_support.dart';

// One photo per message, message i holding entry 'i.0'.
ChatMediaEntry _entry(int messageId) => ChatMediaEntry(
  messageId: messageId,
  item: photo('$messageId.0'),
  sender: 'sender $messageId',
  date: DateTime(2026),
);

void main() {
  late FakeChatMediaHistory history;
  late MessageMediaState state;
  late BuildContext context;

  final counter = find.byKey(const ValueKey('mpx-viewer-counter'));
  final morph = find.byKey(const ValueKey('mpx-viewer-morph'));

  setUp(() {
    history = FakeChatMediaHistory({
      ChatMediaFilter.pictures: [for (var i = 0; i < 300; i++) _entry(i)],
    })..hold = true;
    state = MessageMediaState();
    addTearDown(state.dispose);
  });

  final composer = find.byKey(const ValueKey('composer'));
  final copy = find.byKey(const ValueKey('mpx-viewer-flight-copy'));

  Future<void> host(WidgetTester tester, {ViewerFlightLink? link}) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cache = AssetCacheScope(producer: FakeAssetProducer());
    addTearDown(cache.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: child!,
        ),
        home: AssetCacheProvider(
          scope: cache,
          // The chat's shape: the list and, over it, the flight layer in
          // the glass source; the composer over the source's bottom.
          child: GlassSourceScope(
            child: Stack(
              fit: StackFit.expand,
              children: [
                GlassSource(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Builder(
                        builder: (c) {
                          context = c;
                          return const SizedBox.expand();
                        },
                      ),
                      if (link != null) ViewerFlightLayer(link: link),
                    ],
                  ),
                ),
                const Positioned(
                  key: ValueKey('composer'),
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 240,
                  child: ColoredBox(color: Color(0x80000000)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Taps message 150's photo; the open runs on in the background.
  void tap({Rect? band, ViewerFlightLink? link}) {
    final item = photo('150.0');
    unawaited(
      ChatMediaViewer.open(
        context,
        MediaViewerRequest(
          messageId: 150,
          items: [item.id],
          index: 0,
          originRect: const Rect.fromLTWH(10, 500, 120, 90),
          rectOf: (_) => null,
        ),
        [item],
        chat: ChatMediaViewerContext(
          chatId: 'chat-1',
          entriesOf: (id) => [_entry(id)],
          history: history,
          state: state,
          visibleBand: switch (band) {
            final band? => () => band,
            null => null,
          },
          flightLink: link,
        ),
      ),
    );
  }

  MediaViewerState viewer(WidgetTester tester) =>
      tester.state<MediaViewerState>(find.byType(MediaViewer));

  Future<void> settle(WidgetTester tester) async {
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> closeViewer(WidgetTester tester) async {
    unawaited(viewer(tester).close());
    await settle(tester);
  }

  testWidgets('the flight starts cut to the visible band of the chat: the '
      'bottom of the cell under the composer does not show', (tester) async {
    await host(tester);
    // The cell runs to 590; the composer starts at 560.
    const band = Rect.fromLTRB(0, 60, 400, 560);
    tap(band: band);
    await tester.pump();
    await tester.pump();
    final clip = find
        .descendant(of: morph, matching: find.byType(ClipRect))
        .first;
    final box = tester.getRect(clip);
    final shown = tester
        .widget<ClipRect>(clip)
        .clipper!
        .getClip(box.size)
        .shift(box.topLeft)
        .intersect(tester.getRect(morph));
    expect(shown.bottom, closeTo(560, 0.5));
    expect(shown.top, closeTo(500, 0.5));
    await settle(tester);
    await closeViewer(tester);
  });

  testWidgets('with the chat\'s flight layer the picture flies under the '
      'composer too: the layer, in the glass source under the composer, '
      'draws the whole cell where the viewer cuts it at the band', (
    tester,
  ) async {
    final link = ViewerFlightLink();
    addTearDown(link.dispose);
    await host(tester, link: link);
    const band = Rect.fromLTRB(0, 60, 400, 560);
    tap(band: band, link: link);
    await tester.pump();
    await tester.pump();
    expect(
      find.descendant(of: find.byType(GlassSource), matching: copy),
      findsOneWidget,
    );
    expect(find.descendant(of: composer, matching: copy), findsNothing);
    expect(tester.getRect(copy), tester.getRect(morph));
    // The cell runs to 590, under the composer from 560.
    expect(tester.getRect(copy).bottom, closeTo(590, 0.5));
    expect(tester.getRect(composer).top, 560);
    await settle(tester);
    expect(copy, findsNothing);
    unawaited(viewer(tester).close());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(copy, findsOneWidget);
    await settle(tester);
    expect(copy, findsNothing);
  });

  testWidgets('the route is up on the tap\'s frame, while the list has not '
      'answered', (tester) async {
    await host(tester);
    tap();
    await tester.pump();

    expect(find.byType(MediaViewer), findsOneWidget);
    expect(history.pending, 1, reason: 'the list is still being asked');
    expect(viewer(tester).index, 0);
    expect(state.isViewerHidden(const MediaItemId('150.0')), isTrue);

    history.release();
    await tester.pump();
    await closeViewer(tester);
  });

  testWidgets('the item shown and its open stay put while its neighbours, '
      'then the count, arrive', (tester) async {
    await host(tester);
    tap();
    await tester.pump();
    // The morph's first frame.
    await tester.pump();
    final open = viewer(tester).policy.openDuration;
    await tester.pump(open ~/ 3);
    final at = tester.getRect(morph);

    // The neighbours, found near the item, with no count yet.
    history
      ..countsKnown = false
      ..release();
    await tester.pump();
    expect(tester.getRect(morph), at);
    expect(viewer(tester).isOpen, isFalse);
    // Indexed from the first entry held while the count is not known.
    expect(viewer(tester).index, 48);

    // The count: the list's place of the item.
    history
      ..hold = false
      ..countsKnown = true
      ..changed();
    await tester.pump();
    await tester.pump();
    expect(viewer(tester).index, 150);
    expect(tester.getRect(morph), at);
    expect(state.isViewerHidden(const MediaItemId('150.0')), isTrue);

    // The morph ends when it would have: it never started again.
    await tester.pump(open - open ~/ 3 + const Duration(milliseconds: 1));
    expect(viewer(tester).isOpen, isTrue);
    await closeViewer(tester);
  });

  testWidgets('no counter while the count is not known; "N of M" once it '
      'is', (tester) async {
    await host(tester);
    tap();
    await tester.pump();
    history
      ..countsKnown = false
      ..release();
    await settle(tester);
    expect(viewer(tester).isOpen, isTrue);
    expect(counter, findsNothing);

    history
      ..hold = false
      ..countsKnown = true
      ..changed();
    await settle(tester);
    expect(counter, findsOneWidget);
    // "151 of 300": the item's place in the whole list.
    expect(viewer(tester).index, 150);
    expect(
      tester.widget<MediaViewer>(find.byType(MediaViewer)).source.count,
      300,
    );
    await closeViewer(tester);
  });
}
