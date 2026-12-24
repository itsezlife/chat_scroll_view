import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_draft_store.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/large_emoji_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/message_corner_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/quick_reaction_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/shipped_packs_seed.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/archive_hidden_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/archive_hint_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/swipe_action_setting.dart';
import 'package:chat_scroll_view_example/src/features/presence/last_seen_privacy.dart';
import 'package:content_model/content_model.dart';
import 'package:panel_presentation/panel_presentation.dart';

/// What [AppStores.load] reads from the key-value store.
typedef LoadedStores = ({
  RecentsStore recents,
  ContentLibrary library,
  PreferenceStore preferences,
  KeyboardHeightStore keyboardHeights,
  DockWidthStore dockWidths,
  LargeEmojiSetting largeEmoji,
  MessageCornerSetting messageCorners,
  LastSeenPrivacySetting lastSeen,
  ArchiveHiddenSetting archiveHidden,
  ArchiveHintSetting archiveHint,
  SwipeActionSetting swipeAction,
  QuickReactionSetting quickReaction,
  ChatCenterBandStore centerBands,
  ChatDraftStore drafts,
  ShippedPacksSeed packSeed,
  DemoChatServer chatServer,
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
  /// packs (ADR 044); the demo server's chats are the ones an earlier run's
  /// sends are in, its peer reading what the user sent [peerReadDelay]
  /// after it is stored (never, when null).
  static Future<LoadedStores> load(
    KeyValueStore storage,
    TeardownStack teardowns, {
    Duration? peerReadDelay,
  }) async {
    // Beside the others; a record waits on nine at most.
    final lastSeenLoad = LastSeenPrivacySetting.load(
      storage,
    ).then((setting) => teardowns.own(setting, (setting) => setting.dispose()));
    final archiveHiddenLoad = ArchiveHiddenSetting.load(
      storage,
    ).then((setting) => teardowns.own(setting, (setting) => setting.dispose()));
    final archiveHintLoad = ArchiveHintSetting.load(storage);
    final swipeActionLoad = SwipeActionSetting.load(
      storage,
    ).then((setting) => teardowns.own(setting, (setting) => setting.dispose()));
    final quickReactionLoad = QuickReactionSetting.load(
      storage,
    ).then((setting) => teardowns.own(setting, (setting) => setting.dispose()));
    final (
      recents,
      library,
      preferences,
      keyboardHeights,
      dockWidths,
      largeEmoji,
      messageCorners,
      packSeed,
      chatServer,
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
      LargeEmojiSetting.load(storage).then(
        (setting) => teardowns.own(setting, (setting) => setting.dispose()),
      ),
      MessageCornerSetting.load(storage).then(
        (setting) => teardowns.own(setting, (setting) => setting.dispose()),
      ),
      ShippedPacksSeed.load(storage),
      // The outbox disposes it too once open; a second dispose does
      // nothing.
      DemoChatServer.load(
        storage,
        readDelay: peerReadDelay,
      ).then((server) => teardowns.own(server, (server) => server.dispose())),
    ).wait;
    final lastSeen = await lastSeenLoad;
    final archiveHidden = await archiveHiddenLoad;
    final archiveHint = await archiveHintLoad;
    final swipeAction = await swipeActionLoad;
    final quickReaction = await quickReactionLoad;
    return (
      recents: recents,
      library: library,
      preferences: preferences,
      keyboardHeights: keyboardHeights,
      dockWidths: dockWidths,
      largeEmoji: largeEmoji,
      messageCorners: messageCorners,
      lastSeen: lastSeen,
      archiveHidden: archiveHidden,
      archiveHint: archiveHint,
      swipeAction: swipeAction,
      quickReaction: quickReaction,
      centerBands: ChatCenterBandStore(storage),
      drafts: ChatDraftStore(storage),
      packSeed: packSeed,
      chatServer: chatServer,
    );
  }
}
