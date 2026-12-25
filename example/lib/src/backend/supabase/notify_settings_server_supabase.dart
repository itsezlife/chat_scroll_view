import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_server.dart';
import 'package:content_model/content_model.dart';

/// The signed-in user's notification settings on the backend.
final class NotifySettingsServer$Supabase implements NotifySettingsServer {
  /// The settings [_client] answers.
  const NotifySettingsServer$Supabase(this._client);

  final BackendClient _client;

  @override
  Future<AccountNotifySettings> get() async =>
      BackendAdapter.notifySettingsOf(await _client.notifySettings());

  @override
  Future<AccountNotifySettings> set(
    ChatKind kind,
    KindNotifySettings settings,
  ) async => BackendAdapter.notifySettingsOf(
    await _client.setNotifySettings(
      kind: BackendRequestAdapter.notifyKindOf(kind),
      mutedUntil: BackendRequestAdapter.mutedUntilOf(settings.mute),
      preview: settings.preview,
    ),
  );

  @override
  Future<AccountNotifySettings> reset() async =>
      BackendAdapter.notifySettingsOf(await _client.resetNotifySettings());
}
