import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/notify_settings_server.dart';
import 'package:content_model/content_model.dart';

/// The in-process server's notification settings: kept by its update log,
/// which logs each change. Every call goes the way of the server's other
/// requests ([ChatServerRequests]); one that is cut off is
/// [NotifySettingsUnreachable].
final class NotifySettingsServer$Fake implements NotifySettingsServer {
  /// The settings [_log] keeps, of [_server]'s account.
  const NotifySettingsServer$Fake(this._server, this._log);

  final ChatServer$Fake _server;
  final SyncSource$Fake _log;

  @override
  Future<AccountNotifySettings> get() =>
      _reach(ChatServerRequest.notifySettings, () => _log.notifySettings);

  @override
  Future<AccountNotifySettings> set(
    ChatKind kind,
    KindNotifySettings settings,
  ) => _change(() => _log.notifySettings.withKind(kind, settings));

  @override
  Future<AccountNotifySettings> reset() =>
      _change(() => AccountNotifySettings.standard);

  Future<AccountNotifySettings> _change(
    AccountNotifySettings Function() next,
  ) => _reach(ChatServerRequest.changeNotifySettings, () {
    _log.setNotifySettings(next());
    return _log.notifySettings;
  });

  Future<AccountNotifySettings> _reach(
    ChatServerRequest request,
    AccountNotifySettings Function() handler,
  ) async {
    try {
      return await _server.requests.answer(request, handler);
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(NotifySettingsUnreachable(error), stackTrace);
    }
  }
}
