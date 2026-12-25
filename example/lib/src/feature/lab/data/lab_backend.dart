import 'package:chat_scroll_view_example/src/backend/fake/account_backend_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/presence_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport_fake.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';

/// The in-process server behind the app, as the debug tools drive it: each
/// part is null where the app does not run over it.
///
/// Only it and the initialization ask whether the backend is the in-process
/// one; the rest of the app never does.
final class LabBackend {
  /// The debug side of [dependencies]' backend.
  const LabBackend(this._dependencies);

  final Dependencies _dependencies;

  AccountBackend$Fake? get _fake => switch (_dependencies.backend) {
    final AccountBackend$Fake fake => fake,
    _ => null,
  };

  /// The server itself.
  DemoChatServer? get server => _fake?.server;

  /// The account's update log, while account sync follows it.
  DemoUpdateLog? get log =>
      _dependencies.accountSync == null ? null : _fake?.log;

  /// The peers' presence, while the app shows presence.
  DemoPresence? get presence =>
      _dependencies.presence == null ? null : _fake?.presence;

  /// The in-process end of the uploads, while a transfer engine sends to it.
  DemoUploadTransport? get uploads => switch (_dependencies.backend.uploads) {
    final DemoUploadTransport uploads when _dependencies.transfers != null =>
      uploads,
    _ => null,
  };
}
