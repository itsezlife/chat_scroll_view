import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatSwipeAction;
import 'package:chat_scroll_view_example/src/common/l10n/app_language_setting.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_settings.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/chat_draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/message_settings.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/shipped_packs_seed.dart';
import 'package:content_model/content_model.dart';
import 'package:panel_presentation/panel_presentation.dart';

/// What [AppStores.load] reads from the key-value store.
typedef LoadedStores = ({
  RecentsStore recents,
  ContentLibrary library,
  PreferenceStore preferences,
  KeyboardHeightStore keyboardHeights,
  DockWidthStore dockWidths,
  StoredSetting<bool> largeEmoji,
  StoredSetting<int> largeEmojiDesktopLimit,
  StoredSetting<int> messageCorners,
  StoredSetting<LastSeenPrivacy> lastSeen,
  StoredSetting<bool> archiveHidden,
  StoredSetting<bool> archiveHintShown,
  StoredSetting<bool> archiveHelpShown,
  StoredSetting<ChatSwipeAction?> swipeAction,
  AppLanguageSetting language,
  ChatCenterBandStore centerBands,
  ChatDraftStore drafts,
  ShippedPacksSeed packSeed,
});

/// The stores the app keeps in the key-value store, each in a namespace of
/// its own, and how they are loaded at start.
///
/// A store never exists unloaded: each is awaited once, before anything that
/// reads it is made.
abstract final class AppStores {
  /// The key-value namespace of the recents store.
  static const String recentsNamespace = 'recents';

  /// The key-value namespace of the content library.
  static const String libraryNamespace = 'library';

  /// The key-value namespace of the preference store.
  static const String preferencesNamespace = 'preferences';

  /// The limits of the content library without a subscription: 5 favourite
  /// stickers and 200 saved GIFs, and the 30 recent stickers it keeps.
  static const LibraryLimits libraryLimits = LibraryLimits(
    favouriteStickers: 5,
    savedGifs: 200,
  );

  /// Loads every store over [storage], side by side, and registers on
  /// [teardowns] each one that is freed: one that loaded beside a sibling
  /// that failed is still freed.
  ///
  /// The recents are the emoji's, by frequency; the content library holds
  /// the recent and favourite stickers, the saved GIFs and the installed
  /// packs (ADR 044).
  static Future<LoadedStores> load(
    KeyValueStore storage,
    TeardownStack teardowns,
  ) async {
    Future<StoredSetting<T>> setting<T>(
      SettingDeclaration<T> declaration,
    ) async {
      final setting = await declaration.load(storage);
      teardowns.add(setting.dispose);
      return setting;
    }

    // Beside the stores; a record waits on nine at most.
    final settings = (
      setting(MessageSettings.largeEmoji),
      setting(MessageSettings.largeEmojiDesktopLimit),
      setting(MessageSettings.corners),
      setting(LastSeenPrivacy.setting),
      setting(ChatListSettings.archiveHidden),
      setting(ChatListSettings.archiveHintShown),
      setting(ChatListSettings.archiveHelpShown),
      setting(ChatListSettings.swipeAction),
    ).wait;
    final languageLoad = AppLanguageSetting.load(
      storage,
    ).then((setting) => teardowns.own(setting, (setting) => setting.dispose()));
    final (
      recents,
      library,
      preferences,
      keyboardHeights,
      dockWidths,
      packSeed,
    ) = await (
      KeyValueRecentsStore.load(
        storage,
        namespace: recentsNamespace,
      ).then((store) => teardowns.own(store, (store) => store.dispose())),
      StoredContentLibrary.load(
        KeyValueLibraryStorage(storage, namespace: libraryNamespace),
        limits: libraryLimits,
      ).then(
        // Its dispose commits what is still in an undo window.
        (library) => teardowns.own(library, (library) => library.dispose()),
      ),
      KeyValuePreferenceStore.load(
        storage,
        namespace: preferencesNamespace,
      ).then((store) => teardowns.own(store, (store) => store.dispose())),
      KeyboardHeightStore.open(storage),
      DockWidthStore.open(storage),
      ShippedPacksSeed.load(storage),
    ).wait;
    final (
      largeEmoji,
      largeEmojiDesktopLimit,
      messageCorners,
      lastSeen,
      archiveHidden,
      archiveHintShown,
      archiveHelpShown,
      swipeAction,
    ) = await settings;
    final language = await languageLoad;
    return (
      recents: recents,
      library: library,
      preferences: preferences,
      keyboardHeights: keyboardHeights,
      dockWidths: dockWidths,
      largeEmoji: largeEmoji,
      largeEmojiDesktopLimit: largeEmojiDesktopLimit,
      messageCorners: messageCorners,
      lastSeen: lastSeen,
      archiveHidden: archiveHidden,
      archiveHintShown: archiveHintShown,
      archiveHelpShown: archiveHelpShown,
      swipeAction: swipeAction,
      language: language,
      centerBands: ChatCenterBandStore(storage),
      drafts: ChatDraftStore(storage),
      packSeed: packSeed,
    );
  }
}
