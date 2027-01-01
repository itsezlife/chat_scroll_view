/// What the open chat puts over itself opens once for a burst of taps.
///
/// **Seam:** [ChatSurfaces$Screen] over a page under the app's chrome, each
/// surface asked for twice in one frame, as two taps on the button that asks
/// for it are.
library;

import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/link_url_dialog.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart' show MediaViewerRequest;
import 'package:mpx_ui/mpx_ui.dart' show MediaViewer;

import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late Dependencies dependencies;
  late BulletinController bulletins;
  late _Opened opened;

  Future<ChatSurfaces$Screen> start(WidgetTester tester) async {
    dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    bulletins = BulletinController();
    addTearDown(bulletins.dispose);
    opened = _Opened();
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext home;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [opened],
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              home = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    opened.count = 0;
    return ChatSurfaces$Screen(
      context: () => home,
      l10n: () => TestL10n.en,
      packs: dependencies.panel.packs,
      journal: dependencies.journal,
      clipboard: dependencies.clipboard,
      editor: dependencies.editor,
      pictures: dependencies.pictures,
      speech: dependencies.speech,
    );
  }

  final cats = Pack(
    id: const PackId('cats'),
    kind: PackKind.stickers,
    title: 'Cats',
    items: const [],
  );

  testWidgets('the sheet of a pack', (tester) async {
    final surfaces = await start(tester);
    Future<void> open() => surfaces.openPack(
      AnimatedEmojiPack.packId,
      bulletins: bulletins,
      kind: PackKind.emoji,
      onPick: (_) {},
      onCopy: (_) {},
    );
    open().ignore();
    open().ignore();
    await _settle(tester);
    expect(opened.count, 1);

    await tester.binding.handlePopRoute();
    await _settle(tester);
    open().ignore();
    await _settle(tester);
    expect(opened.count, 2, reason: 'the guard lifted with the sheet');
  });

  testWidgets('the sheet of the emoji packs', (tester) async {
    final surfaces = await start(tester);
    for (var i = 0; i < 2; i++) {
      surfaces
          .openEmojiPacks(
            const [AnimatedEmojiPack.packId],
            bulletins: bulletins,
            onPick: (_) {},
            onCopy: (_) {},
          )
          .ignore();
    }
    await _settle(tester);
    expect(opened.count, 1);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets('the question before the recents are cleared, the second '
        'answered no (${platform.name})', (tester) async {
      final surfaces = await start(tester);
      final first = surfaces.confirmClearRecents(SemanticKind.sticker);
      final second = surfaces.confirmClearRecents(SemanticKind.sticker);
      await _settle(tester);
      final panel = ChromeStringsPresets.english.panel;
      expect(find.text(panel.clearRecentStickersMessage), findsOneWidget);
      expect(await second, isFalse);

      await tester.tap(find.text(panel.clearAction));
      await _settle(tester);
      expect(await first, isTrue);
      expect(find.text(panel.clearRecentStickersMessage), findsNothing);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets(
    'the question before a pack goes, the second answered no',
    (tester) async {
      final surfaces = await start(tester);
      final requests = [
        (edit: LibraryEdit$RemovePack(cats.id, cats.kind), pack: cats),
      ];
      final first = surfaces.confirmPackRemoval(requests);
      final second = surfaces.confirmPackRemoval(requests);
      await _settle(tester);
      expect(await second, isFalse);
      expect(opened.count, lessThanOrEqualTo(1));

      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(await first, isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('the question for a lost source, the second answered with '
      'none', (tester) async {
    final surfaces = await start(tester);
    final first = surfaces.askForLostSource(
      const MediaItemId('item'),
      LostSource.file,
    );
    final second = surfaces.askForLostSource(
      const MediaItemId('item'),
      LostSource.file,
    );
    await _settle(tester);
    expect(find.text(TestL10n.en.sourceLostTitle), findsOneWidget);
    expect(await second, isNull);

    await tester.tap(find.text(TestL10n.en.sourceLostCancel));
    await _settle(tester);
    expect(await first, isNull);
    expect(find.text(TestL10n.en.sourceLostTitle), findsNothing);
  });

  testWidgets("a link's actions", (tester) async {
    final surfaces = await start(tester);
    for (var i = 0; i < 2; i++) {
      surfaces.openLinkActions(
        title: 'A',
        url: 'https://a.test',
        onOpen: () {},
        onCopied: (_) {},
      );
    }
    await _settle(tester);
    expect(opened.count, 1);
  });

  testWidgets('the viewer of a picture', (tester) async {
    final surfaces = await start(tester);
    final photo = MediaItem(
      id: const MediaItemId('1.0'),
      descriptor: BundledPhotos.harbour.descriptor,
    );
    void open() => surfaces.openViewer(
      tester.element(find.byType(SizedBox).last),
      MediaViewerRequest(
        messageId: 1,
        items: [photo.id],
        index: 0,
        originRect: const Rect.fromLTWH(10, 10, 100, 100),
        rectOf: (_) => null,
      ),
      [photo],
      chat: (_) => ChatMediaViewerContext(
        chatId: 'chat',
        entriesOf: (_) => [
          ChatMediaEntry(
            messageId: 1,
            item: photo,
            sender: 'Ada',
            date: DateTime(2026),
          ),
        ],
      ),
    );
    final cell = tester.element(find.byType(SizedBox).last);
    open();
    open();
    await tester.pump();
    expect(opened.count, 1);
    await _settle(tester);
    expect(find.byType(MediaViewer), findsOneWidget);

    await tester.binding.handlePopRoute();
    for (var i = 0; i < 3; i++) {
      await _settle(tester);
    }
    expect(find.byType(MediaViewer), findsNothing);
    expect(cell.mounted, isTrue);
    open();
    await _settle(tester);
    expect(opened.count, 2, reason: 'the guard lifted with the viewer');
  });

  testWidgets("a link's address, the second answered with none", (
    tester,
  ) async {
    await start(tester);
    final ask = LinkUrlDialog.promptOver(dependencies.clipboard);
    final page = tester.element(find.byType(SizedBox).last);
    final first = ask(page, null);
    final second = ask(page, null);
    await _settle(tester);
    expect(find.byType(ChromeAlert), findsOneWidget);
    expect(await second, isNull);

    await tester.enterText(find.byType(TextField), 'https://a.test');
    await tester.tap(find.text('OK'));
    await _settle(tester);
    expect(await first, 'https://a.test');
  });
}

/// Counts the routes pushed.
final class _Opened extends NavigatorObserver {
  int count = 0;

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) => count++;
}
