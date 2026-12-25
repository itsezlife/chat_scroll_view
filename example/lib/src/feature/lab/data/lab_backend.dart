import 'package:chat_scroll_view_example/src/backend/fake/account_backend_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/presence_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport_fake.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show Transfers;

/// The in-process server behind the app, as the debug tools drive it: each
/// part is null where the app does not run over it.
///
/// Only it and the initialization ask whether the backend is the in-process
/// one; the rest of the app never does.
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
  DemoUploadTransport? get uploads => switch (_account.backend.uploads) {
    final DemoUploadTransport uploads when _transfers != null => uploads,
    _ => null,
  };
}
