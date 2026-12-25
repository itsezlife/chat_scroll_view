import 'package:chat_outbox/chat_outbox.dart' show OutboxIdStore;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_chats_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_commands_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_seeds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/mention_directory_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/notify_settings_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/presence_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport_fake.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show BundledMessages;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/mention_directory.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/push_devices.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

/// The account on the in-process server: its chats, update log, presence and
/// uploads all in this process, reachable while the app's connection says so.
final class AccountBackend$Fake implements AccountBackend {
  AccountBackend$Fake._({
    required this.server,
    required this.log,
    required this.commands,
    required this.link,
    required this.messages,
    required this.history,
    required this.session,
    required this.chats,
    required ValueListenable<bool> reachable,
  }) : _reachable = reachable;

  /// The account over [server], its log loaded from [store] (kept for the
  /// run without one).
  ///
  /// The log starts with the chats the app ships ([BundledAccount]), each
  /// with the draft [draftOf] reads from the device. Null where nothing reads
  /// the log, which then lists no chat.
  ///
  /// [link] is the server's on the connection status and [reachable] the
  /// same as a listenable; [cut] says at a command's own time that nothing
  /// gets through. [commandLatency] is how long a chat list command
  /// takes, an edit, a delete and a read mark too. The chats start with
  /// [bundledMessages], a showcase with [showcaseClips] among its bodies.
  ///
  /// The user's own media is told to [media] as its messages are read, the
  /// newest of each chat at once: the chat list's thumbs draw before any chat
  /// is opened. [ids] keeps the device's row ids.
  static Future<AccountBackend$Fake> open({
    required DemoChatServer server,
    required Future<RichText?> Function(ChatId chatId)? draftOf,
    required TransportLink link,
    required ValueListenable<bool> reachable,
    required bool Function() cut,
    required Duration commandLatency,
    required BundledMessages bundledMessages,
    required OutgoingMedia media,
    required OutboxIdStore ids,
    List<String> showcaseClips = const [],
    KeyValueStore? store,
  }) async {
    final seed = switch (draftOf) {
      final draftOf? => await BundledAccount.seed(
        user: AccountSession$Fake.me.name,
        at: server.seededAt,
        draftOf: draftOf,
      ),
      null => _emptySeed,
    };
    final log = await DemoUpdateLog.load(
      server: server,
      chats: seed.chats,
      self: AccountSession$Fake.me,
      drafts: seed.drafts,
      seedArchived: seed.archived,
      seedUnread: seed.unread,
      reachable: reachable,
      store: store,
    );
    final rows = ChatServerRows(media);
    for (final chat in seed.chats) {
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
      log: log,
      commands: commands,
      link: link,
      messages: AccountMessages$Fake(
        server,
        rows: rows,
        cut: cut,
        latency: commandLatency,
        commands: commands,
        ids: ids,
      ),
      history: ChatHistoryRemote$Fake(
        server,
        rows,
        ChatSeeds(
          messages: bundledMessages,
          user: AccountSession$Fake.me.name,
          at: server.seededAt,
          showcaseClips: showcaseClips,
        ),
      ),
      session: AccountSession$Fake(messages: bundledMessages),
      chats: AccountChats$Fake(messages: bundledMessages),
      reachable: reachable,
    );
  }

  static const FakeAccountSeed _emptySeed = (
    chats: [],
    drafts: {},
    archived: {},
    unread: {},
  );

  /// The server itself.
  final DemoChatServer server;

  /// The account's update log.
  final DemoUpdateLog log;

  final ValueListenable<bool> _reachable;

  @override
  final AccountSession session;

  @override
  SyncSource get sync => log;

  /// Null: the feed goes and comes back with [link].
  @override
  ValueListenable<bool>? get feed => null;

  DemoPresence? _$presence;

  /// Made on first use: a run without presence hears none and starts none
  /// of its timers.
  @override
  DemoPresence get presence => _$presence ??= DemoPresence(
    log: log,
    server: server,
    self: AccountSession$Fake.me.id,
    reachable: _reachable,
  );

  @override
  final ChatHistoryRemote history;

  @override
  final AccountMessages messages;

  @override
  final AccountCommands$Fake commands;

  @override
  NotifySettingsServer$Fake get notifySettings =>
      NotifySettingsServer$Fake(log);

  @override
  AccountPush get push =>
      (registry: const PushRegistry$None(), tokens: const NoPushTokens());

  @override
  final DemoUploadTransport uploads = DemoUploadTransport();

  @override
  final TransportLink link;

  @override
  final AccountChats chats;

  @override
  MentionDirectory get mentions => const MentionDirectory$Fake();

  bool _$disposed = false;

  /// Frees the presence and the log; the server and [link] are their
  /// makers'.
  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$presence?.dispose();
    log.dispose();
  }
}
