import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/backend/push_devices.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_chats_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_commands_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_library_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_messages_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_reactions_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_session_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport_observed.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/chat_history_remote_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/notify_settings_server_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/opened_content_server_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/presence_source_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/push_registry_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_project.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/sync_source_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:mpx_transfer/mpx_transfer.dart' show UploadTransport;

/// The account on a Supabase project: the session's user's log over the
/// account sync functions and Realtime, everything else that user's RPCs.
final class AccountBackend$Supabase implements AccountBackend {
  /// The account on [project].
  ///
  /// The session's user is kept in [store].
  /// [monitor] is the app's connection status, on which the backend has a
  /// link of its own.
  /// [uploads] stands in for the backend's storage, which takes no media
  /// yet. [describe] is what the app knows of a piece of content, for the
  /// chat list's previews.
  factory AccountBackend$Supabase(
    SupabaseProject project, {
    required ConnectionMonitor monitor,
    required KeyValueStore store,
    required UploadTransport uploads,
    required DescribeContent describe,
  }) {
    // Read from its calls' answers: a network the device reports that
    // carries nothing reads connecting at the first call it leaves
    // unanswered, and Auth's health endpoint is probed until it answers.
    // Up at launch: the launch's first call tells.
    final link = TransportLink(
      monitor,
      reachable: true,
      probe: project.transport.probe,
    );
    // The one client: every call goes under the link's eye.
    final client = BackendClient(
      BackendTransport$Observed(project.transport, link: link),
    );
    final joined = BackendSession(client: client, store: store);
    final session = AccountSession$Supabase(joined, url: project.url);
    final commands = AccountCommands$Supabase(client);
    return AccountBackend$Supabase._(
      session: session,
      sync: SyncSource$Supabase(
        client: client,
        session: joined,
        describe: describe,
      ),
      presence: PresenceSource$Supabase(client: client, session: joined),
      history: ChatHistoryRemote$Supabase(client, session: session),
      messages: AccountMessages$Supabase(
        client,
        session: session,
        commands: commands,
      ),
      commands: commands,
      reactions: AccountReactions$Supabase(client, session: joined),
      openedContent: OpenedContentServer$Supabase(client, session: joined),
      notifySettings: NotifySettingsServer$Supabase(client),
      push: (
        registry: PushRegistry$Supabase(client),
        tokens: const NoPushTokens(),
      ),
      uploads: uploads,
      link: link,
      chats: const AccountChats$Supabase(),
      library: AccountLibrary$Supabase(client: client, session: joined),
    );
  }

  AccountBackend$Supabase._({
    required this.session,
    required this.sync,
    required this.presence,
    required this.history,
    required this.messages,
    required this.commands,
    required this.reactions,
    required this.openedContent,
    required this.notifySettings,
    required this.push,
    required this.uploads,
    required TransportLink link,
    required this.chats,
    required this.library,
  }) : _link = link;

  @override
  final AccountSession session;

  @override
  final SyncSource$Supabase sync;

  @override
  ValueListenable<bool> get feed => sync.live;

  @override
  final PresenceRemote presence;

  @override
  final ChatHistoryRemote history;

  @override
  final AccountMessages messages;

  @override
  final AccountCommands$Supabase commands;

  @override
  final AccountReactions reactions;

  @override
  final OpenedContentServer openedContent;

  @override
  final NotifySettingsServer$Supabase notifySettings;

  @override
  final AccountPush push;

  @override
  final UploadTransport uploads;

  final TransportLink _link;

  @override
  late final ValueListenable<bool> reachable = ValueListenableBridge(_link);

  @override
  final AccountChats chats;

  /// The server lists neither a chat's members nor its tags yet.
  @override
  MentionDirectory get mentions => const MentionDirectory.none();

  @override
  final AccountLibrary library;

  bool _$disposed = false;

  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    library.dispose();
    sync.dispose();
    _link.dispose();
  }
}
