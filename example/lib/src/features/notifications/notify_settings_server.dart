import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/demo_update_log.dart';
import 'package:chat_scroll_view_example/src/features/notifications/notify_settings_codec.dart';
import 'package:content_model/content_model.dart';

/// Where the account's notification settings per kind of chat live: the
/// server, which the push sender obeys and which logs every change for
/// every device (the `notify_settings` update).
///
/// Each call answers the whole settings as the server keeps them after it.
abstract interface class NotifySettingsServer {
  /// The settings now.
  Future<AccountNotifySettings> get();

  /// Sets [kind]'s settings to [settings].
  Future<AccountNotifySettings> set(ChatKind kind, KindNotifySettings settings);

  /// Puts every kind back to on with preview.
  Future<AccountNotifySettings> reset();
}

/// The backend's: `get_notify_settings`, `set_notify_settings` and
/// `reset_notify_settings`, as the signed-in user.
final class BackendNotifySettingsServer implements NotifySettingsServer {
  /// The settings RPCs over [transport].
  const BackendNotifySettingsServer(this._transport);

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

/// The demo server's: kept by its update log, which logs each change.
final class DemoNotifySettingsServer implements NotifySettingsServer {
  /// The settings [log] keeps.
  const DemoNotifySettingsServer(this._log);

  final DemoUpdateLog _log;

  @override
  Future<AccountNotifySettings> get() async => _log.notifySettings;

  @override
  Future<AccountNotifySettings> set(
    ChatKind kind,
    KindNotifySettings settings,
  ) async {
    _log.setNotifySettings(_log.notifySettings.withKind(kind, settings));
    return _log.notifySettings;
  }

  @override
  Future<AccountNotifySettings> reset() async {
    _log.setNotifySettings(AccountNotifySettings.standard);
    return _log.notifySettings;
  }
}
