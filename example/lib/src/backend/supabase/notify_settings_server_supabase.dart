import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_codec.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_server.dart';
import 'package:content_model/content_model.dart';

/// The backend's notification settings: `get_notify_settings`,
/// `set_notify_settings` and `reset_notify_settings`, as the signed-in
/// user.
final class NotifySettingsServer$Supabase implements NotifySettingsServer {
  /// The settings RPCs over [transport].
  const NotifySettingsServer$Supabase(this._transport);

  final BackendTransport _transport;

  static const NotifySettingsCodec _codec = NotifySettingsCodec();

  @override
  Future<AccountNotifySettings> get() => _call('get_notify_settings', const {});

  @override
  Future<AccountNotifySettings> set(
    ChatKind kind,
    KindNotifySettings settings,
  ) {
    final wire = NotifySettingsCodec.kindOf(settings);
    return _call('set_notify_settings', {
      'p_kind': NotifySettingsCodec.kindName(kind),
      'p_muted_until': wire['muted_until'],
      'p_preview': wire['preview'],
    });
  }

  @override
  Future<AccountNotifySettings> reset() =>
      _call('reset_notify_settings', const {});

  Future<AccountNotifySettings> _call(
    String function,
    Map<String, Object?> params,
  ) async => switch (await _transport.rpc(function, params)) {
    final Map<String, Object?> json => _codec.decode(json),
    final other => throw FormatException(
      '$function answered ${other.runtimeType}',
    ),
  };
}
