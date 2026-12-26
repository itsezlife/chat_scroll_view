import 'package:chat_outbox/chat_outbox.dart' show OutboxIdStore;
import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_chats.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_link.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/mention_directory.dart';
import 'package:chat_scroll_view_example/src/backend/fake/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/presence_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport.dart';
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/backend/push_devices.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

/// The account on the in-process server: its chats, update log, presence and
/// uploads all in this process, reachable while the app's connection says so.
final class AccountBackend$Fake implements AccountBackend {
  AccountBackend$Fake._({
    required this.server,
    required this.serverLink,
    required this.log,
    required this.commands,
    required this.messages,
    required this.history,
    required this.session,
    required this.chats,
  });

  /// The account of [server], as its seed has it, its log loaded from
  /// [store] (kept for the run without one).
  ///
  /// The log starts with the chats of the server's seed, each with the draft
  /// [draftOf] reads from the device. Null where nothing reads the log, which
  /// then lists no chat.
  ///
  /// The server's link opens on [monitor], the app's connection status,
  /// whose network going cuts it off; without a log to catch up over, it acts
  /// the catch-up of a reconnect. [commandLatency] is how long a chat list command
  /// takes, an edit, a delete and a read mark too; what goes through the server's
  /// `requests` has its own.
  ///
  /// The user's own media is told to [media] as its messages are read, the
  /// newest of each chat at once: the chat list's thumbs draw before any chat
  /// is opened. [describe] is what the app knows of a piece of content, for
  /// the chat list's previews. [ids] keeps the device's row ids.
  static Future<AccountBackend$Fake> open({
    required ChatServer$Fake server,
    required Future<RichText?> Function(ChatId chatId)? draftOf,
    required ConnectionMonitor monitor,
    required Duration commandLatency,
    required OutgoingMediaRegistry media,
    required DescribeContent describe,
    required OutboxIdStore ids,
    KeyValueStore? store,
  }) async {
    bool cut() => !monitor.network;
    final link = ChatServerLink(monitor, actsCatchUp: draftOf == null);
    server.requests.isCut = () => !link.reachable.value;
    final log = await SyncSource$Fake.load(
      server: server,
      listsChats: draftOf != null,
      // The server names its own content; the app, what only the device has.
      describe: (key) => server.library.descriptorOf(key) ?? describe(key),
      drafts: switch (draftOf) {
        final draftOf? => await _draftsOf(server.seed, draftOf),
        null => const {},
      },
      reachable: link.reachable,
      store: store,
    );
    final rows = ChatServerRows(media);
    for (final chat in log.directory) {
      if (server.history(chat.id).lastOrNull case final newest?) {
        rows.mediaOf(newest);
      }
    }
    final commands = AccountCommands$Fake(
      log,
      cut: cut,
      stateLatency: commandLatency,
    );
    return AccountBackend$Fake._(
      server: server,
      serverLink: link,
      log: log,
      commands: commands,
      messages: AccountMessages$Fake(
        server,
        rows: rows,
        cut: cut,
        latency: commandLatency,
        commands: commands,
        ids: ids,
      ),
      history: ChatHistoryRemote$Fake(server, rows),
      session: AccountSession$Fake(server.seed),
      chats: AccountChats$Fake(server),
    );
  }

  // The drafts the device kept of the account's chats, a blank one left out:
  // each dates its chat from the first frame.
  static Future<Map<ChatId, ChatDraft>> _draftsOf(
    AccountSeed seed,
    Future<RichText?> Function(ChatId chatId) draftOf,
  ) async {
    final chats = [for (final chat in seed.listed) chat.id];
    final now = DateTime.now().toUtc();
    // Side by side: the first frame waits for them.
    final kept = await [for (final chat in chats) draftOf(chat)].wait;
    return {
      for (final (index, chat) in chats.indexed)
        if (kept[index] case final text? when text.plain.trim().isNotEmpty)
          chat: ChatDraft(text: text, date: now),
    };
  }

  /// The server itself.
  final ChatServer$Fake server;

  /// The account's update log.
  final SyncSource$Fake log;

  /// The server's link, with the switch that silences it.
  final ChatServerLink serverLink;

  @override
  final AccountSession session;

  @override
  SyncSource get sync => log;

  /// Null: the feed goes and comes back with [link].
  @override
  ValueListenable<bool>? get feed => null;

  PresenceSource$Fake? _$presence;

  /// Made on first use: a run without presence hears none and starts none
  /// of its timers.
  @override
  PresenceSource$Fake get presence => _$presence ??= PresenceSource$Fake(
    log: log,
    server: server,
    reachable: serverLink.reachable,
  );

  @override
  final ChatHistoryRemote history;

  @override
  final AccountMessages messages;

  @override
  final AccountCommands$Fake commands;

  @override
  AccountReactions get reactions => AccountReactions$Fake(server);

  @override
  NotifySettingsServer$Fake get notifySettings =>
      NotifySettingsServer$Fake(log);

  @override
  AccountPush get push =>
      (registry: const PushRegistry$None(), tokens: const NoPushTokens());

  @override
  final UploadTransport$Fake uploads = UploadTransport$Fake();

  @override
  TransportLink get link => serverLink.link;

  @override
  final AccountChats chats;

  @override
  MentionDirectory get mentions => MentionDirectory$Fake(server.seed);

  @override
  late final AccountLibrary library = AccountLibrary$Fake(server);

  bool _$disposed = false;

  /// Frees the presence, the log and the link; the server is its maker's.
  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    server.requests.isCut = () => true;
    _$presence?.dispose();
    library.dispose();
    log.dispose();
    serverLink.dispose();
  }
}
