import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/presence_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_session_supabase.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:mpx_transfer/mpx_transfer.dart' show Transfers;

/// The in-process server behind the app, as the debug tools drive it: each
/// part is null where the app does not run over it.
///
/// Only it and the initialization ask which server the backend is; the rest of the app never does.
final class LabBackend {
  /// The debug side of [_account]'s backend; [_transfers] is the engine that
  /// uploads to it, null where a fake stands in for one.
  const LabBackend(this._account, {Transfers? transfers})
    : _transfers = transfers;

  final Account _account;
  final Transfers? _transfers;

  AccountBackend$Fake? get _fake => switch (_account.backend) {
    final AccountBackend$Fake fake => fake,
    _ => null,
  };

  /// The server itself.
  ChatServer$Fake? get server => _fake?.server;

  /// What the server gives its rights on; the demo's own over another server,
  /// which does not say.
  ChatServerTerms get terms => server?.terms ?? const ChatServerTerms();

  /// Silences the server while the device keeps its network.
  ValueNotifier<bool>? get silent => _fake?.serverLink.silent;

  /// The address of the Supabase project the app runs over; null over the
  /// in-process server.
  String? get supabaseUrl => switch (_account.backend.session) {
    AccountSession$Supabase(:final url) => url,
    _ => null,
  };

  /// The account's update log, while account sync follows it.
  SyncSource$Fake? get log => switch (_account) {
    Account$Synced() => _fake?.log,
    Account$Unsynced() => null,
  };

  /// The peers' presence, while the app shows presence.
  PresenceSource$Fake? get presence => switch (_account) {
    Account$Synced(presence: _?) => _fake?.presence,
    _ => null,
  };

  /// The in-process end of the uploads, while a transfer engine sends to it.
  UploadTransport$Fake? get uploads => switch (_account.backend.uploads) {
    final UploadTransport$Fake uploads when _transfers != null => uploads,
    _ => null,
  };
}
