import 'dart:async';

import 'package:account_cache_drift/account_cache_drift.dart'
    show DriftSyncStore;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/storage/database.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_presence.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/connection_status.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/chat_draft_store.dart'
    show ChatDraftStore, ComposerDraft;
import 'package:chat_scroll_view_example/src/feature/message/data/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/demo_transfers.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:mpx/mpx.dart' show NetworkClass;

/// The connection of [AccountComposition.connection] and the two switches a
/// debug panel cuts it with.
typedef AccountConnection = ({
  DemoConnection connection,
  DemoNetworkCut networkCut,
  foundation.ValueNotifier<bool> serverSilent,
});

/// The signed-in account over its backend: the connection status, account
/// sync with the chat list and the receipts, and presence.
abstract final class AccountComposition {
  /// The app's connection status over the device's [network].
  ///
  /// The network cut is read by the server and the transfer engine too. The
  /// silent-server switch keeps the device's network and stops the
  /// in-process server answering: the status reads connecting. [synced] says
  /// account sync runs, which shows Updating for its own differences; else
  /// the connection acts a catch-up.
  static AccountConnection connection({
    required TeardownStack teardowns,
    required foundation.ValueListenable<NetworkClass> network,
    required bool synced,
  }) {
    final networkCut = teardowns.own(DemoNetworkCut(), (cut) => cut.dispose());
    final serverSilent = teardowns.own(
      foundation.ValueNotifier<bool>(false),
      (silent) => silent.dispose(),
    );
    final connection = teardowns.own(
      DemoConnection(
        network: network,
        cut: networkCut,
        serverSilent: serverSilent,
        grace: AppPlatformPolicy.current().connectionGrace,
        actsCatchUp: !synced,
      ),
      (connection) => connection.dispose(),
    );
    return (
      connection: connection,
      networkCut: networkCut,
      serverSilent: serverSilent,
    );
  }

  /// The account's draft of a chat whose composer holds [draft]: its text,
  /// or null for none, and for one that edits a message, which is not a
  /// draft of the list.
  static RichText? draftOf(ComposerDraft? draft) => switch (draft) {
    ComposerDraft(:final markdown, editing: null) =>
      ChatBodyMarkdown.decodeDraft(markdown),
    _ => null,
  };

  /// Account sync over [backend], started: the engine over [database]'s
  /// account cache (the disposal group: rows, chat list, cursor), the chat
  /// list from the device first, and [outbox]'s receipts; [withPresence]
  /// runs presence beside it.
  ///
  /// The log is the backend's. The app's visibility is the engine's
  /// foreground and the live feed's resubscribe its reconnect. A cache filled
  /// from another log is dropped first. Only the device is waited for: the
  /// network part, the launch's difference and the live feed, lands later,
  /// and the status shows Updating meanwhile. [network] is
  /// read as sync starts.
  static Future<({AccountSync sync, AccountPresence? presence})> sync({
    required TeardownStack teardowns,
    required AccountBackend backend,
    required Database database,
    required MessageCache messageCache,
    required KeyValueStore storage,
    required ChatDraftStore drafts,
    required foundation.ValueListenable<LastSeenPrivacy> lastSeen,
    required DemoConnection connection,
    required DemoOutbox outbox,
    required foundation.ValueListenable<NetworkClass> network,
    required bool withPresence,
  }) async {
    final store = DriftSyncStore(database);
    final storedUser = await backend.session.storedUser();
    await AccountCacheOwner.claim(
      storage,
      store,
      AccountCacheOwner(backend.session.account, user: storedUser?.id.value),
    );
    final bundled = {
      for (final chat in backend.chats.bundled) ChatId.ofAccount(chat.chat),
    };
    // The user's own media in the chats' newest messages comes from where it
    // was picked: told again now, the chat list's thumbs of it draw and warm
    // before any chat is opened.
    outbox
      ..knowNewestMedia(bundled)
      // The chat list's commands reach the account through the outbox's
      // action log.
      ..commands = backend.commands;
    // The composer's draft of a bundled chat is the account's draft of it:
    // the row shows it, dates the chat by it, and a send clears it.
    void onDraft(ChatId chatId, ComposerDraft? draft) {
      if (!bundled.contains(chatId)) return;
      unawaited(backend.commands.draft(chatId, draftOf(draft)));
    }

    drafts.addWriteListener(onDraft);
    teardowns.add(() => drafts.removeWriteListener(onDraft));
    final sync = teardowns.own<AccountSync>(
      AccountSync(
        source: backend.sync,
        store: store,
        outbox: outbox.outbox,
        // When the log answers too long, each cached chat catches up on its
        // own, where the server can list its changes; that is the only place
        // the per-chat catch-up still runs.
        chatBoxes: switch (backend.history.changes) {
          final changes? => MessageCatchUp(
            cache: messageCache,
            server: changes,
          ),
          null => null,
        },
        connection: connection.monitor,
        policy: AppPlatformPolicy.current().syncPolicy,
      ),
      (sync) => sync.dispose(),
    );
    // A feed that drops on its own is the status's too: connecting while it
    // is down.
    if (backend.feed case final feed?) {
      teardowns.add(connection.followLink(feed));
    }
    final presence = withPresence
        ? _presence(
            teardowns: teardowns,
            backend: backend,
            sync: sync,
            outbox: outbox,
            // The user's own actions never come back to them; before the
            // first join the id is unknown and nothing is the user's.
            self: (backend.session.user ?? storedUser)?.id ?? const UserId(-1),
          )
        : null;
    if (withPresence) {
      // Keeps the server told who sees the user's last seen time.
      teardowns.add(
        LastSeenPrivacyPublisher(lastSeen, backend.presence.setPrivacy).dispose,
      );
    }
    outbox.followSync(sync.engine, sync.receipts);
    // The launch's count cutoff: the larger one on a network the user does
    // not pay for by the byte.
    sync.start(onWifi: network.value == NetworkClass.unmetered);
    // Presence beside it, shown from the start when the app is in front:
    // its first heartbeat and requests go out behind the first frame.
    presence?.start();
    return (sync: sync, presence: presence);
  }

  // The account's presence over the backend's, beside [sync]: its chat list
  // gives a chat's kind and peer, its engine the messages heard, and the
  // outbox's uploads are the user's upload actions.
  static AccountPresence _presence({
    required TeardownStack teardowns,
    required AccountBackend backend,
    required AccountSync sync,
    required DemoOutbox outbox,
    required UserId self,
  }) {
    final platform = AppPlatformPolicy.current();
    return teardowns.own(
      AccountPresence(
        source: backend.presence,
        self: self,
        policy: platform.presencePolicy,
        blurHides: platform.presenceBlurHides,
        engine: sync.engine,
        isSaved: backend.chats.isSaved,
        summaryOf: (chat) {
          for (final summary in sync.chatList.value) {
            if (summary.chat == chat) return summary;
          }
          return null;
        },
        senderOf: backend.presence.userOf,
      ),
      (presence) => presence.dispose(),
    )..followUploads(outbox.unsentChanges, () => outbox.uploadingKinds);
  }
}
