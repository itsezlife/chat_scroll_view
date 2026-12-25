import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_chats_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_commands_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/notify_settings_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/presence_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport_fake.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show BundledMessages;
import 'package:chat_scroll_view_example/src/feature/notifications/data/push_devices.dart';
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
  /// gets through. [user] is the name the user's messages go out under, and
  /// [commandLatency] how long a chat list command takes. The chats open with
  /// [bundledMessages], a showcase with [showcaseClips] among its bodies.
  static Future<AccountBackend$Fake> open({
    required DemoChatServer server,
    required Future<RichText?> Function(String chatId)? draftOf,
    required String user,
    required TransportLink link,
    required ValueListenable<bool> reachable,
    required bool Function() cut,
    required Duration commandLatency,
    required BundledMessages bundledMessages,
    required AccountMessages messages,
    List<String> showcaseClips = const [],
    KeyValueStore? store,
  }) async {
    final seed = switch (draftOf) {
      final draftOf? => await BundledAccount.seed(user: user, draftOf: draftOf),
      null => _emptySeed,
    };
    final log = await DemoUpdateLog.load(
      server: server,
      chats: seed.chats,
      user: user,
      drafts: seed.drafts,
      seedArchived: seed.archived,
      seedUnread: seed.unread,
      reachable: reachable,
      store: store,
    );
    return AccountBackend$Fake._(
      server: server,
      log: log,
      commands: AccountCommands$Fake(
        log,
        cut: cut,
        stateLatency: commandLatency,
      ),
      link: link,
      messages: messages,
      chats: AccountChats$Fake(
        messages: bundledMessages,
        user: user,
        showcaseClips: showcaseClips,
      ),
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
  AccountSession get session => const AccountSession$Fake();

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
    self: DemoPresence.user,
    reachable: _reachable,
  );

  @override
  ChatHistoryRemote get history => ChatHistoryRemote$Fake(server);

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

/// The in-process server's one user, signed in from the start.
///
/// Ticket 13 makes the session a real one for both servers.
final class AccountSession$Fake implements AccountSession {
  /// The user's session.
  const AccountSession$Fake();

  @override
  String get account => 'demo';

  @override
  UserId get user => DemoPresence.user;

  @override
  Future<UserId?> storedUser() async => null;

  @override
  Future<UserId> signIn() async => user;
}
