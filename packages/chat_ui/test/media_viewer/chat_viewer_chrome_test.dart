/// The viewer's icons are chrome icons: each button of its top bar and each
/// row of its menu draws the chrome icon of its role, at the bar's icon size
/// in the viewer's foreground colour, and keeps its label for semantics.
///
/// **Seam:** `ChatMediaViewer.open` over an `AssetCacheProvider` with a
/// `FakeAssetProducer`, with the actions of `ChatViewerChrome.actionsFor`.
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
  group('actionsFor', () {
    test('each action carries the chrome icon of its role', () {
      final actions = ChatViewerChrome.actionsFor(
        photo('1.0'),
        allowed: {MediaItemAction.share},
        canForward: true,
        canDelete: true,
        saveLabel: 'Save to Gallery',
        onAction: (_, _) {},
      );
      expect(
        [
          for (final action in actions)
            (action.label, (action.icon! as ChromeIcon).id),
        ],
        [
          ('Forward', ChromeIconId.forward),
          ('Delete', ChromeIconId.delete),
          ('Save to Gallery', ChromeIconId.save),
          ('Share', ChromeIconId.share),
        ],
      );
    });

    test('every action has a stock chrome icon', () {
      for (final action in ChatViewerAction.values) {
        expect(
          ChromeIconRegistry.stock.contains(ChatViewerChrome.iconOf(action)),
          isTrue,
          reason: action.name,
        );
      }
    });
  });

  group('the open viewer', () {
    late BuildContext context;

    Future<void> openViewer(WidgetTester tester) async {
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
            actionsOf: (entry) => ChatViewerChrome.actionsFor(
              entry.item,
              allowed: {MediaItemAction.share},
              canForward: true,
              canDelete: true,
              saveLabel: 'Save to Gallery',
              onAction: (_, _) {},
            ),
          ),
        ),
      );
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Finder iconOf(ChromeIconId id) => find.byWidgetPredicate(
      (widget) => widget is ChromeIcon && widget.id == id,
    );

    testWidgets('the top bar draws back, forward, delete and more as chrome '
        'icons at 24 in the foreground, each under its label', (tester) async {
      final semantics = tester.ensureSemantics();
      await openViewer(tester);
      final foreground = tester
          .widget<MediaViewer>(find.byType(MediaViewer))
          .tokens
          .foreground;

      for (final (id, label) in [
        (ChromeIconId.back, 'Back'),
        (ChromeIconId.forward, 'Forward'),
        (ChromeIconId.delete, 'Delete'),
        (ChromeIconId.more, 'More'),
      ]) {
        expect(iconOf(id), findsOneWidget, reason: id.value);
        // A stock font glyph in the icon theme's colour, at 24.
        final glyph = find.descendant(
          of: iconOf(id),
          matching: find.byType(Icon),
        );
        expect(tester.getSize(glyph), const Size.square(24));
        final icon = tester.widget<Icon>(glyph);
        expect(
          IconTheme.of(tester.element(glyph)).color,
          foreground,
          reason: id.value,
        );
        expect(icon.icon?.fontFamily, 'Lucide', reason: id.value);
        expect(
          find.ancestor(of: iconOf(id), matching: find.bySemanticsLabel(label)),
          findsOneWidget,
          reason: label,
        );
      }
      semantics.dispose();
    });

    testWidgets('the video controls take play, pause and settings as chrome '
        'icons', (tester) async {
      await openViewer(tester);
      final chrome = tester
          .widget<MediaViewer>(find.byType(MediaViewer))
          .chrome!;
      expect(
        [
          for (final icon in [
            chrome.playIcon,
            chrome.pauseIcon,
            chrome.settingsIcon,
          ])
            (icon! as ChromeIcon).id,
        ],
        [ChromeIconId.play, ChromeIconId.pause, ChromeIconId.settings],
      );
      for (final id in [ChromeIconId.play, ChromeIconId.pause]) {
        expect(ChromeIconRegistry.stock.contains(id), isTrue, reason: id.value);
      }
    });

    testWidgets('the menu rows draw save and share as chrome icons beside '
        'their labels', (tester) async {
      await openViewer(tester);
      await tester.tap(find.byKey(const ValueKey('mpx-viewer-more')));
      await tester.pump(const Duration(milliseconds: 500));

      for (final (id, label) in [
        (ChromeIconId.save, 'Save to Gallery'),
        (ChromeIconId.share, 'Share'),
      ]) {
        expect(iconOf(id), findsOneWidget, reason: id.value);
        expect(find.text(label), findsOneWidget);
        expect(
          tester.getCenter(iconOf(id)).dy,
          moreOrLessEquals(tester.getCenter(find.text(label)).dy, epsilon: 1),
          reason: '$label sits on its icon\'s row',
        );
      }
    });
  });
}
