import 'package:content_model/content_model.dart';

/// Where the account's notification settings per kind of chat live: the
/// server, which the push sender obeys and which logs every change for
/// every device (the `notify_settings` update).
///
/// Each call answers the whole settings as the server keeps them after it.
/// One that does not reach the server fails with [NotifySettingsUnreachable];
/// any other failure is the server's refusal.
abstract interface class NotifySettingsServer {
  /// The settings now.
  Future<AccountNotifySettings> get();

  /// Sets [kind]'s settings to [settings].
  Future<AccountNotifySettings> set(ChatKind kind, KindNotifySettings settings);

  /// Puts every kind back to on with preview.
  Future<AccountNotifySettings> reset();
}

/// A [NotifySettingsServer] was not reached: asked again later, it may answer.
final class NotifySettingsUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const NotifySettingsUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => switch (cause) {
    final cause? => '$cause',
    null => 'The server was not reached',
  };
}
