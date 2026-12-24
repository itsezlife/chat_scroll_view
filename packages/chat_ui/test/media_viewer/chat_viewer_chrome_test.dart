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
import 'package:content_model/content_model.dart' show MediaItem;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeAssetProducer;
import 'package:mpx_ui/mpx_ui.dart';

import 'chat_media_support.dart';

void main() {
  group('actionsFor', () {
    // The media viewer's list for a chat item: Forward in the bar; in the
    // menu Save, a gap, Show in chat, Reply, Share, Delete.
    List<ViewerAction> all({void Function(MediaItem, ChatViewerAction)? on}) =>
        ChatViewerChrome.actionsFor(
          photo('1.0'),
          allowed: {MediaItemAction.share},
          canForward: true,
          canDelete: true,
          canShowInChat: true,
          canReply: true,
          saveLabel: 'Save to Gallery',
          onAction: on ?? (_, _) {},
        );

    test('the rows, their place and their icons, in the reference order', () {
      expect(
        [
          for (final action in all())
            (
              action.label,
              action.inBar,
              action.endsGroup,
              switch (action.icon) {
                ChromeIcon(:final id) => id.value,
                _ => 'glyph',
              },
            ),
        ],
        [
          ('Forward', true, false, 'forward'),
          ('Save to Gallery', false, true, 'save'),
          ('Show in chat', false, false, 'glyph'),
          ('Reply', false, false, 'reply'),
          ('Share', false, false, 'share'),
          ('Delete', false, false, 'delete'),
        ],
      );
    });

    test('rows the chat does not allow are left out', () {
      final actions = ChatViewerChrome.actionsFor(
        photo('1.0'),
        allowed: const {},
        canForward: false,
        canDelete: false,
        onAction: (_, _) {},
      );
      expect(actions, isEmpty);
    });

    test('Edit stands where the item may be edited, after Reply, and reaches '
        'the host with the open viewer', () async {
      final log = <String>[];
      final actions = ChatViewerChrome.actionsFor(
        photo('1.0'),
        allowed: {MediaItemAction.share},
        canForward: false,
        canDelete: false,
        canReply: true,
        editLabel: 'Edit photo',
        onEdit: (item, request) async {
          log.add('${item.id}');
          await request.closeViewer();
        },
        onAction: (_, action) => log.add(action.name),
      );
      expect(
        [for (final action in actions) action.label],
        ['Reply', 'Edit photo', 'Share'],
      );
      await actions[1].onSelected(
        ViewerActionRequest(
          index: 0,
          item: const GalleryItem(MediaKey.remote('photo')),
          openFile: () async => null,
          captureFrame: () async => null,
          closeViewer: () async => log.add('close'),
        ),
      );
      expect(log, ['${photo('1.0').id}', 'close']);
    });

    test('Show in chat and Reply close the viewer before the host acts; the '
        'others do not', () async {
      final log = <String>[];
      final actions = all(on: (_, action) => log.add(action.name));
      for (final action in actions) {
        await action.onSelected(
          ViewerActionRequest(
            index: 0,
            item: const GalleryItem(MediaKey.remote('photo')),
            openFile: () async => null,
            captureFrame: () async => null,
            closeViewer: () async => log.add('close'),
          ),
        );
      }
      expect(log, [
        'forward',
        'save',
        'close',
        'showInChat',
        'close',
        'reply',
        'share',
        'delete',
      ]);
    });

    test('every action but Show in chat has a stock chrome icon', () {
      for (final action in ChatViewerAction.values) {
        switch (ChatViewerChrome.iconOf(action)) {
          case ChromeIcon(:final id):
            expect(
              ChromeIconRegistry.stock.contains(id),
              isTrue,
              reason: action.name,
            );
          case _:
            expect(action, ChatViewerAction.showInChat);
        }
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
              canShowInChat: true,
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

    testWidgets('the top bar draws back, forward and more as chrome icons at '
        '24 in the foreground, each under its label; Delete is in the menu', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openViewer(tester);
      final foreground = tester
          .widget<MediaViewer>(find.byType(MediaViewer))
          .tokens
          .foreground;

      for (final (id, label) in [
        (ChromeIconId.back, 'Back'),
        (ChromeIconId.forward, 'Forward'),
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
      expect(iconOf(ChromeIconId.delete), findsNothing);
      semantics.dispose();
    });

    testWidgets('every top bar button presses with the chrome ink: a quarter '
        'white circle of 20 around its centre; a tap still acts', (
      tester,
    ) async {
      await openViewer(tester);

      for (final label in ['Back', 'Forward', 'More']) {
        final ink = find.descendant(
          of: find.bySemanticsLabel(label),
          matching: find.byType(ChromeInk),
        );
        expect(ink, findsOneWidget, reason: label);
        final widget = tester.widget<ChromeInk>(ink);
        expect(widget.color, const Color(0x40FFFFFF), reason: label);
        expect(widget.circleRadius, 20, reason: label);
        expect(tester.getSize(ink), const Size.square(56), reason: label);
      }

      // The more button opens the menu through its ink.
      await tester.tap(
        find.descendant(
          of: find.bySemanticsLabel('More'),
          matching: find.byType(ChromeInk),
        ),
      );
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Save to Gallery'), findsOneWidget);
    });

    testWidgets('the video controls take play, pause and settings as chrome '
        'icons, the play button one morphing glyph and the settings button '
        'the speed badge', (tester) async {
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
      final context = tester.element(find.byType(MediaViewer));
      for (final playing in [true, false]) {
        final icon =
            chrome.playPauseIcon!(context, playing: playing)
                as AnimatedChromeGlyph<ChromePlayPauseGlyphState>;
        expect(icon.glyph, ChatViewerChrome.playPauseGlyph);
        expect(
          icon.state,
          playing
              ? ChromePlayPauseGlyphState.pause
              : ChromePlayPauseGlyphState.play,
        );
      }
      expect(
        (chrome.settingsIconOf!(context, 1.5) as ChatViewerSettingsIcon).speed,
        1.5,
      );
    });

    testWidgets('the menu rows draw save, share and delete as chrome icons '
        'beside their labels, a gap after the save', (tester) async {
      await openViewer(tester);
      await tester.tap(find.byKey(const ValueKey('mpx-viewer-more')));
      await tester.pump(const Duration(milliseconds: 500));

      final save = tester.getRect(
        find.byKey(ChromeMenuRow.keyOf('viewer-more-0')),
      );
      final show = tester.getRect(
        find.byKey(ChromeMenuRow.keyOf('viewer-more-1')),
      );
      expect(show.top - save.bottom, ChromeMenuStyle.standard.gapHeight);
      expect(find.text('Show in chat'), findsOneWidget);
      for (final (id, label) in [
        (ChromeIconId.save, 'Save to Gallery'),
        (ChromeIconId.share, 'Share'),
        (ChromeIconId.delete, 'Delete'),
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
