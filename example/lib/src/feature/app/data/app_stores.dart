import 'package:chat_scroll_view_example/src/common/l10n/app_language.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_settings.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_stores.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store_stored.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/available_reactions_setting.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/message_settings.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/held_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/shipped_packs_seed.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:content_model/content_model.dart';
import 'package:panel_presentation/panel_presentation.dart';

/// What [AppStores.load] reads from the key-value store.
typedef LoadedStores = ({
  RecentsStore recents,
  ContentLibrary library,
  PreferenceStore preferences,
  KeyboardHeightStore keyboardHeights,
  DockWidthStore dockWidths,
  MessageSettingsGroup messages,
  ChatListStores chatList,
  StoredSetting<LastSeenPrivacy> lastSeen,
  StoredSetting<AppLanguage> language,
  KeptEdits keptEdits,
  StoredSetting<AvailableReactions> availableReactions,
  ChatCenterBandStore centerBands,
  DraftStore$Stored drafts,
  ShippedPacksSeed packSeed,
  HeldContent heldContent,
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
      setting(AppLanguage.setting),
    ).wait;
    final quickReactionLoad = (
      setting(QuickReactionSetting.actionSetting),
      setting(QuickReactionSetting.reactionSetting),
      setting(QuickReactionSetting.controlSetting),
      setting(AvailableReactionsSetting.declaration),
    ).wait;
    final keptEditsLoad = KeptEdits.load(
      storage,
    ).then((kept) => teardowns.own(kept, (kept) => kept.dispose()));
    final heldContentLoad = HeldContent.load(
      storage,
    ).then((held) => teardowns.own(held, (held) => held.dispose()));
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
      language,
    ) = await settings;
    final (quickAction, quickReaction, quickControl, availableReactions) =
        await quickReactionLoad;
    final keptEdits = await keptEditsLoad;
    final heldContent = await heldContentLoad;
    return (
      recents: recents,
      library: library,
      preferences: preferences,
      keyboardHeights: keyboardHeights,
      dockWidths: dockWidths,
      messages: MessageSettingsGroup(
        largeEmoji: largeEmoji,
        largeEmojiDesktopLimit: largeEmojiDesktopLimit,
        corners: messageCorners,
        quickReaction: QuickReactionSetting(
          action: quickAction,
          reaction: quickReaction,
          control: quickControl,
        ),
        availableReactions: availableReactions.value,
      ),
      chatList: ChatListStores(
        archiveHidden: archiveHidden,
        archiveHintShown: archiveHintShown,
        archiveHelpShown: archiveHelpShown,
        swipeAction: swipeAction,
      ),
      lastSeen: lastSeen,
      language: language,
      keptEdits: keptEdits,
      availableReactions: availableReactions,
      centerBands: ChatCenterBandStore(storage),
      drafts: DraftStore$Stored(storage),
      packSeed: packSeed,
      heldContent: heldContent,
    );
  }
}
