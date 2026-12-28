import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_shell/panel_shell.dart';
import 'package:panel_shell/testing.dart';

ChromeStrings stringsWith({
  String Function(String)? tabLabel,
  String? searchFieldLabel,
}) {
  final base = ChromeStringsPresets.english;
  return ChromeStrings(
    panel: PanelStrings(
      tabLabel: tabLabel ?? base.panel.tabLabel,
      categoryTitle: base.panel.categoryTitle,
      recentlyUsedTitle: base.panel.recentlyUsedTitle,
      favouriteStickersTitle: base.panel.favouriteStickersTitle,
      searchResultsTitle: base.panel.searchResultsTitle,
      searchHint: base.panel.searchHint,
      searchEmpty: base.panel.searchEmpty,
      clearRecentsTitle: base.panel.clearRecentsTitle,
      clearRecentsMessage: base.panel.clearRecentsMessage,
      clearAction: base.panel.clearAction,
      cancelAction: base.panel.cancelAction,
      copyAction: base.panel.copyAction,
      removeRecentAction: base.panel.removeRecentAction,
      clearRecentAction: base.panel.clearRecentAction,
      colorAllTitle: base.panel.colorAllTitle,
      gifsEmpty: base.panel.gifsEmpty,
      stickersEmpty: base.panel.stickersEmpty,
      gifsFailed: base.panel.gifsFailed,
      retryAction: base.panel.retryAction,
      clearRecentStickersTitle: base.panel.clearRecentStickersTitle,
      clearRecentStickersMessage: base.panel.clearRecentStickersMessage,
      sendStickerAction: base.panel.sendStickerAction,
      sendEmojiAction: base.panel.sendEmojiAction,
      sendGifAction: base.panel.sendGifAction,
      sendWithoutSoundAction: base.panel.sendWithoutSoundAction,
      addToFavouritesAction: base.panel.addToFavouritesAction,
      removeFromFavouritesAction: base.panel.removeFromFavouritesAction,
      viewPackAction: base.panel.viewPackAction,
      deleteFromRecentAction: base.panel.deleteFromRecentAction,
      copyEmojiAction: base.panel.copyEmojiAction,
      saveGifAction: base.panel.saveGifAction,
      deleteGifAction: base.panel.deleteGifAction,
      removePackAction: base.panel.removePackAction,
      unavailableTab: base.panel.unavailableTab,
    ),
    composer: base.composer,
    formatting: base.formatting,
    editMenu: base.editMenu,
    packSheet: base.packSheet,
    bulletin: const BulletinStrings(
      undoAction: 'Undo',
      dismissAction: 'Dismiss',
    ),
    attach: ChromeStringsPresets.english.attach,
    media: ChromeStringsPresets.english.media,
    connection: ChromeStringsPresets.english.connection,
    chatList: ChromeStringsPresets.english.chatList,
    presence: ChromeStringsPresets.english.presence,
    notification: ChromeStringsPresets.english.notification,
    reaction: ChromeStringsPresets.english.reaction,
    semantics: SemanticsStrings(
      panelOpened: base.semantics.panelOpened,
      panelClosed: base.semantics.panelClosed,
      pageSelected: base.semantics.pageSelected,
      searchFieldLabel: searchFieldLabel ?? base.semantics.searchFieldLabel,
      searchResultCount: base.semantics.searchResultCount,
      backspaceAction: base.semantics.backspaceAction,
      variantsAction: base.semantics.variantsAction,
      categoryStripLabel: base.semantics.categoryStripLabel,
      stickerPackStripLabel: base.semantics.stickerPackStripLabel,
      reactionChip: base.semantics.reactionChip,
    ),
  );
}

void main() {
  final emoji = FakePanelPage(
    'emoji',
    search: true,
    actions: const [PageAction.backspace()],
  ).page;
  final stickers = FakePanelPage('stickers').page;

  group('PanelSemanticsRule', () {
    test('passes when everything resolves to text', () {
      expect(
        PanelSemanticsRule.violations(ChromeStringsPresets.english, [
          emoji,
          stickers,
        ]),
        isEmpty,
      );
      PanelSemanticsRule.expectLabelled(ChromeStringsPresets.russian, [
        emoji,
        stickers,
      ]);
    });

    test('fails for a tab whose label key resolves to nothing', () {
      final strings = stringsWith(
        tabLabel: (key) => key == 'stickers' ? '  ' : key,
      );

      expect(PanelSemanticsRule.violations(strings, [emoji, stickers]), [
        'page "stickers": tab label "stickers" is empty',
      ]);
      expect(
        () => PanelSemanticsRule.expectLabelled(strings, [emoji, stickers]),
        throwsA(isA<TestFailure>()),
      );
    });

    test('fails for an action with an empty label', () {
      final unlabelled = FakePanelPage(
        'gif',
        actions: const [
          PageAction(
            id: 'settings',
            icon: ChromeIconId('settings'),
            semanticLabel: _empty,
          ),
        ],
      ).page;

      expect(
        PanelSemanticsRule.violations(ChromeStringsPresets.english, [
          unlabelled,
        ]),
        ['page "gif": action "settings" has no label'],
      );
    });

    test('fails for a searchable page when the field has no label', () {
      final strings = stringsWith(searchFieldLabel: '');

      expect(PanelSemanticsRule.violations(strings, [emoji, stickers]), [
        'page "emoji": the search field has no label',
      ]);
    });
  });
}

String _empty(ChromeStrings strings) => '';
