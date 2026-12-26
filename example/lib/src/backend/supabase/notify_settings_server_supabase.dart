import 'package:chat_scroll_view_example/src/backend/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_settings_dto.dart';
import 'package:content_model/content_model.dart';

/// The signed-in user's notification settings on the backend. A server not
/// reached, or answering something else, is [NotifySettingsUnreachable]; a
/// refusal goes up as [BackendFailure$Refused].
final class NotifySettingsServer$Supabase implements NotifySettingsServer {
  /// The settings [_client] answers.
  const NotifySettingsServer$Supabase(this._client);

  final BackendClient _client;

  @override
  Future<AccountNotifySettings> get() => _reach(_client.notifySettings);

  @override
  Future<AccountNotifySettings> set(
    ChatKind kind,
    KindNotifySettings settings,
  ) => _reach(
    () => _client.setNotifySettings(
      kind: BackendRequestAdapter.notifyKindOf(kind),
      mutedUntil: BackendRequestAdapter.mutedUntilOf(settings.mute),
      preview: settings.preview,
    ),
  );

  @override
  Future<AccountNotifySettings> reset() => _reach(_client.resetNotifySettings);

  // A body that is not the function's is something else answering for it: not
  // reached either.
  static Future<AccountNotifySettings> _reach(
    Future<BackendNotifySettingsDto> Function() call,
  ) async {
    try {
      return BackendAdapter.notifySettingsOf(await call());
    } on BackendFailure$Unreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(NotifySettingsUnreachable(error), stackTrace);
    } on BackendFailure$Malformed catch (error, stackTrace) {
      Error.throwWithStackTrace(NotifySettingsUnreachable(error), stackTrace);
    }
  }
}
