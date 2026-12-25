import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_server.dart';
import 'package:content_model/content_model.dart';

/// The in-process server's notification settings: kept by its update log,
/// which logs each change.
final class NotifySettingsServer$Fake implements NotifySettingsServer {
  /// The settings [log] keeps.
  const NotifySettingsServer$Fake(this._log);

  final SyncSource$Fake _log;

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
