/// The chat viewer's menus: the overflow menu and the video settings open in
/// the classic dark popup at their button, by a tap or by a press slid down
/// out of the button, and act once per choice.
///
/// **Seam:** `ChatMediaViewer.open` (the overflow menu through the viewer's
/// menu seam) and `ChatViewerMenu.present` with a `ViewerSettingsMenu`
/// (the settings), over a real navigator.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeAssetProducer;
import 'package:mpx_ui/mpx_ui.dart';

import 'chat_media_support.dart';

void main() {
  final more = find.byKey(const ValueKey('mpx-viewer-more'));
  Finder row(String id) => find.byKey(ChromeMenuRow.keyOf(id));
  // The check mark a checked row paints at its end.
  final checkMark = find.byWidgetPredicate(
    (widget) =>
        widget is CustomPaint &&
        widget.painter.runtimeType.toString() == '_CheckPainter',
  );

  group('the overflow menu', () {
    late BuildContext context;
    late List<ChatViewerAction> chosen;
    // The host's rights: the save leaves when this turns false and
    // [changes] says so.
    var saveAllowed = true;
    final changes = ValueNotifier(0);
    tearDown(() => saveAllowed = true);

    Future<void> openViewer(WidgetTester tester) async {
      chosen = [];
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final cache = AssetCacheScope(producer: FakeAssetProducer());
      addTearDown(cache.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => ChromeThemeScope(
            palette: const ChromePalette.light(),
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
      );
      final items = [photo('1.0')];
      final entries = [
        ChatMediaEntry(
          messageId: 1,
          item: items.single,
          sender: 'Ada',
          date: DateTime(2026),
        ),
      ];
      unawaited(
        ChatMediaViewer.open(
          context,
          MediaViewerRequest(
            messageId: 1,
            items: [items.single.id],
            index: 0,
            originRect: const Rect.fromLTWH(10, 10, 100, 100),
            rectOf: (_) => null,
          ),
          items,
          chat: ChatMediaViewerContext(
            chatId: 'chat-1',
            entriesOf: (_) => entries,
            changes: changes,
            actionsOf: (entry) => ChatViewerChrome.actionsFor(
              entry.item,
              allowed: {MediaItemAction.share},
              canForward: true,
              canDelete: true,
              saveLabel: saveAllowed ? 'Save to Gallery' : null,
              onAction: (_, action) => chosen.add(action),
            ),
          ),
        ),
      );
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('a tap opens the dark classic popup over the button with the '
        'menu actions; a row acts once', (tester) async {
      await openViewer(tester);
      await tester.tap(more);
      await tester.pumpAndSettle();

      // The package's plain menu does not open under it.
      expect(find.byKey(const ValueKey('mpx-viewer-menu')), findsNothing);
      expect(find.text('Save to Gallery'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      // Dark over a light app.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is ColoredBox &&
              widget.color == ChatViewerMenu.palette.surface,
        ),
        findsWidgets,
      );
      expect(
        tester.widget<Text>(find.text('Share')).style?.color,
        ChatViewerMenu.palette.onSurface,
      );
      // Dropped over the button from its end corner.
      final button = tester.getRect(more);
      final menuRow = tester.getRect(row('viewer-more-0'));
      expect(menuRow.top, lessThan(button.bottom));
      expect(menuRow.right, closeTo(button.right, 1));
      expectChromeText(tester);

      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(chosen, [ChatViewerAction.share]);
      expect(find.text('Share'), findsNothing);
    });

    testWidgets('the open menu loses a row the host takes away and stays up', (
      tester,
    ) async {
      await openViewer(tester);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text('Save to Gallery'), findsOneWidget);

      saveAllowed = false;
      changes.value++;
      await tester.pump();
      await tester.pump();
      expect(find.text('Save to Gallery'), findsNothing);
      expect(find.text('Share'), findsOneWidget);

      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(chosen, [ChatViewerAction.share]);
    });

    testWidgets('a burst of taps on the button opens one menu', (tester) async {
      await openViewer(tester);
      final at = tester.getCenter(more);
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      expect(row('viewer-more-0').evaluate().length, lessThanOrEqualTo(1));
      expect(chosen, isEmpty);
    });

    testWidgets('a press slid down out of the button onto a row and lifted '
        'chooses it', (tester) async {
      await openViewer(tester);
      final button = tester.getRect(more);
      final press = await tester.startGesture(button.center);
      await press.moveTo(button.bottomCenter + const Offset(0, 4));
      await tester.pumpAndSettle();
      expect(row('viewer-more-1'), findsOneWidget);

      await press.moveTo(tester.getCenter(row('viewer-more-1')));
      await tester.pump();
      await press.up();
      await tester.pumpAndSettle();

      expect(chosen, [ChatViewerAction.share]);
      expect(row('viewer-more-1'), findsNothing);
    });
  });

  group('the video settings', () {
    late ValueNotifier<double> speed;
    late List<double> set;
    late List<ViewerQuality> qualitiesSet;
    late PresentedMenu menu;

    Future<void> open(
      WidgetTester tester, {
      List<ViewerQuality> qualities = const [],
    }) async {
      speed = ValueNotifier(1.5);
      addTearDown(speed.dispose);
      set = [];
      qualitiesSet = [];
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext page;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: child!,
          ),
          home: Builder(
            builder: (context) {
              page = context;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      menu = ChatViewerMenu.present(
        page,
        ViewerSettingsMenu(
          anchor: const Rect.fromLTWH(300, 24, 48, 48),
          held: false,
          index: 0,
          item: const GalleryItem(MediaKey.remote('video')),
          strings: const ViewerVideoStrings(),
          settings: ViewerVideoSettings(
            speed: speed,
            speedRule: ViewerPolicy.$Android.video.speed,
            onSpeed: (value) {
              set.add(value);
              speed.value = value;
            },
            qualities: qualities,
            quality: qualities.firstOrNull,
            onQuality: qualitiesSet.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the slider, then the five speeds, the one playing checked', (
      tester,
    ) async {
      await open(tester);

      expect(find.byType(ChromeMenuSpeedSlider), findsOneWidget);
      for (final (_, name) in ChatViewerMenu.presets) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      final slider = tester.getRect(find.byType(ChromeMenuSpeedSlider));
      expect(slider.height, ChromeMenuSpeedSlider.height);
      expect(
        tester.getRect(find.text('Very slow')).top,
        greaterThan(slider.bottom),
      );
      // A check mark paints on the row of the speed playing only.
      expect(
        find.descendant(of: row('viewer-speed-1.5'), matching: checkMark),
        findsWidgets,
      );
      expect(
        find.descendant(of: row('viewer-speed-0.5'), matching: checkMark),
        findsNothing,
      );
      expectChromeText(tester);
    });

    testWidgets('a preset sets its speed once and closes; a burst of taps '
        'sets it once', (tester) async {
      await open(tester);
      final at = tester.getCenter(find.text('Slow'));
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();

      expect(set, [0.5]);
      expect(find.text('Slow'), findsNothing);
      await menu.closed;
    });

    testWidgets('the slider sets the speed as it moves and keeps the menu '
        'open', (tester) async {
      await open(tester);
      final slider = tester.getRect(find.byType(ChromeMenuSpeedSlider));
      final press = await tester.startGesture(slider.center);
      await press.moveBy(Offset(-slider.width / 4, 0));
      await press.moveBy(Offset(-slider.width / 4, 0));
      await tester.pump();
      await press.up();
      await tester.pumpAndSettle();

      expect(set, isNotEmpty);
      expect(set.last, lessThan(1.5));
      // Settled to the rule's tenths.
      for (final value in set) {
        expect((value * 10).roundToDouble(), closeTo(value * 10, 1e-9));
      }
      expect(find.byType(ChromeMenuSpeedSlider), findsOneWidget);
      menu.close();
      await tester.pumpAndSettle();
    });

    testWidgets('with a choice of qualities they take the presets\' place', (
      tester,
    ) async {
      final qualities = [
        const ViewerQuality(label: '720p', key: MediaKey.remote('v720')),
        const ViewerQuality(label: '360p', key: MediaKey.remote('v360')),
      ];
      await open(tester, qualities: qualities);

      expect(find.text('Quality'), findsOneWidget);
      expect(find.text('Normal'), findsNothing);
      await tester.tap(find.text('360p'));
      await tester.pumpAndSettle();
      expect(qualitiesSet, [qualities.last]);
      expect(find.text('360p'), findsNothing);
    });
  });
}
