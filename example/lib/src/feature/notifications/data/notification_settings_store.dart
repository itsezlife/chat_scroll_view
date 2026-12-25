import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_codec.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_server.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:l/l.dart';
import 'package:listen/listen.dart' as listen;

/// The notification settings the device follows, split by where each part
/// lives:
///
/// | Part | Kept by | Changes when |
/// | --- | --- | --- |
/// | per kind of chat: on / off, preview | the server ([NotifySettingsServer]), a copy in the key-value store for a launch offline | the user sets it here, or any device does (the account's `notify_settings` update, [follow]) |
/// | in-app sound, vibrate, preview; in-chat sound; badge | the key-value store | the user sets it here |
///
/// Created loaded ([load]): [value] answers at once. A change shows before
/// its write and its call complete; a server that refuses it puts the
/// server's answer back.
final class NotificationSettingsStore {
  NotificationSettingsStore._(
    this._storage,
    this._defaults,
    NotificationSettings initial,
  ) : _$value = listen.ValueNotifier(initial);

  /// The key-value namespace of the records.
  static const String namespace = 'notification_settings';

  static const String _deviceKey = 'device';
  static const String _accountKey = 'account';
  static const int _version = 1;
  static const NotifySettingsCodec _accountCodec = NotifySettingsCodec();

  final KeyValueStore _storage;
  final NotificationSettings _defaults;
  final listen.ValueNotifier<NotificationSettings> _$value;
  NotifySettingsServer? _$server;
  void Function()? _$stopFollowing;

  /// The settings now, as the notifications model reads them.
  listen.ValueListenable<NotificationSettings> get value => _$value;

  /// [value] as a widget listens to it.
  foundation.ValueListenable<NotificationSettings> get settings =>
      ValueListenableBridge(_$value);

  /// The settings [storage] keeps, the gaps filled from [defaults] (the
  /// platform's preset); a record that does not read is the defaults'.
  static Future<NotificationSettingsStore> load(
    KeyValueStore storage, {
    required NotificationSettings defaults,
  }) async {
    var settings = defaults;
    try {
      if (await storage.read(namespace, _deviceKey) case StoredValue(
        version: _version,
        :final value,
      )) {
        settings = DeviceNotifySettingsCodec(defaults).decode(value);
      }
      if (await storage.read(namespace, _accountKey) case StoredValue(
        version: _version,
        :final value,
      )) {
        settings = switch (jsonDecode(value)) {
          final Map<String, Object?> json => settings.withAccount(
            _accountCodec.decode(json),
          ),
          _ => settings,
        };
      }
    } on Object catch (error, stackTrace) {
      l.w('The notification settings did not read: $error', stackTrace);
    }
    return NotificationSettingsStore._(storage, defaults, settings);
  }

  /// Reads and writes the account's part through [server] from now on, and
  /// asks it for the settings now (behind the caller: an answer replaces
  /// the copy the device kept).
  void connect(NotifySettingsServer server) {
    _$server = server;
    unawaited(_apply(server.get(), 'read'));
  }

  /// Takes every `notify_settings` update [engine] commits as the account's
  /// settings; the returned function stops it.
  void Function() follow(SyncEngine engine) {
    _$stopFollowing?.call();
    final stop = engine.followCommits((commit) {
      for (final update in commit.updates) {
        if (update case SyncUpdate$NotifySettings(:final settings)) {
          _setAccount(settings);
        }
      }
    });
    return _$stopFollowing = stop;
  }

  // --- The account's part -------------------------------------------------------

  /// Sets [kind]'s settings: on the device at once, then on the server.
  Future<void> setKind(ChatKind kind, KindNotifySettings settings) {
    _setAccount(_$value.value.account.withKind(kind, settings));
    return switch (_$server) {
      final server? => _apply(server.set(kind, settings), 'set'),
      null => Future.value(),
    };
  }

  // --- The device's part ----------------------------------------------------------

  /// Sets the in-app settings.
  Future<void> setInApp(InAppNotifySettings inApp) =>
      _setDevice(_$value.value.withDevice(inApp: inApp));

  /// Sets whether the open chat plays its sound.
  Future<void> setInChatSound({required bool on}) =>
      _setDevice(_$value.value.withDevice(inChatSound: on));

  /// Sets what the badge counts.
  Future<void> setBadge(BadgeSettings badge) =>
      _setDevice(_$value.value.withDevice(badge: badge));

  /// Puts every setting back: the device's to the platform's defaults, the
  /// account's to on with preview (on the server too).
  Future<void> reset() async {
    _$value.value = _defaults;
    await Future.wait([
      _storage.remove(namespace, _deviceKey),
      _writeAccount(_defaults.account),
      if (_$server case final server?) _apply(server.reset(), 'reset'),
    ]);
  }

  // --- Writing --------------------------------------------------------------------

  void _setAccount(AccountNotifySettings account) {
    if (account == _$value.value.account) return;
    _$value.value = _$value.value.withAccount(account);
    unawaited(_writeAccount(account));
  }

  Future<void> _writeAccount(AccountNotifySettings account) =>
      _write(_accountKey, jsonEncode(_accountCodec.encode(account)));

  Future<void> _setDevice(NotificationSettings next) async {
    if (next == _$value.value) return;
    _$value.value = next;
    await _write(_deviceKey, DeviceNotifySettingsCodec(_defaults).encode(next));
  }

  Future<void> _write(String key, String value) async {
    try {
      await _storage.write(
        namespace,
        key,
        StoredValue(value, version: _version),
      );
    } on Object catch (error, stackTrace) {
      l.w('The notification settings were not kept: $error', stackTrace);
    }
  }

  // The server's answer is the account's settings; a failure leaves the
  // device's copy, which the next answer or update corrects.
  Future<void> _apply(Future<AccountNotifySettings> call, String what) async {
    try {
      _setAccount(await call);
    } on Object catch (error, stackTrace) {
      l.w('The notification settings $what failed: $error', stackTrace);
    }
  }

  /// Stops following and frees the value.
  void dispose() {
    _$stopFollowing?.call();
    _$value.dispose();
  }
}
