import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/common/storage/notify_settings_codec.dart';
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
/// its write and its call complete, and then:
///
/// | The server | The kind that was changed |
/// | --- | --- |
/// | takes its time | stays as the user set it, whatever older answer or update comes meanwhile |
/// | is not reached | stays so, is kept as unsent and is sent again when the server is reached and at the next launch |
/// | refuses | goes back to what the server says |
///
/// A read that fails leaves the copy the device keeps.
final class NotificationSettingsStore {
  NotificationSettingsStore._(
    this._storage,
    this._defaults,
    NotificationSettings initial,
    this._unsent,
  ) : _$value = listen.ValueNotifier(initial);

  /// The key-value namespace of the records.
  static const String namespace = 'notification_settings';

  static const String _deviceKey = 'device';
  static const String _accountKey = 'account';
  static const String _unsentKey = 'unsent';
  static const int _version = 1;
  static final Codec<AccountNotifySettings, String> _accountCodec =
      const NotifySettingsCodec().fuse(json);

  final KeyValueStore _storage;
  final NotificationSettings _defaults;
  final listen.ValueNotifier<NotificationSettings> _$value;
  NotifySettingsServer? _$server;
  listen.ValueListenable<bool>? _$reachable;

  /// The kinds whose setting here is the user's and not yet the server's: no
  /// answer and no update of the server changes them.
  final Set<ChatKind> _unsent;

  /// The kinds with a call out.
  final Set<ChatKind> _$sending = {};
  bool _$disposed = false;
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
    final unsent = <ChatKind>{};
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
        settings = settings.withAccount(_accountCodec.decode(value));
      }
      if (await storage.read(namespace, _unsentKey) case StoredValue(
        version: _version,
        :final value,
      )) {
        final kinds = value.split(',');
        unsent.addAll(
          ChatKind.values.where(
            (kind) => kinds.contains(NotifySettingsCodec.kindName(kind)),
          ),
        );
      }
    } on Object catch (error, stackTrace) {
      l.w('The notification settings did not read: $error', stackTrace);
    }
    return NotificationSettingsStore._(storage, defaults, settings, unsent);
  }

  /// Reads and writes the account's part through [server] from now on: sends
  /// it what an earlier run could not, and asks it for the settings now
  /// (behind the caller: an answer replaces the copy the device kept).
  ///
  /// [reachable] says when a server that was not reached is worth asking
  /// again.
  void connect(
    NotifySettingsServer server, {
    listen.ValueListenable<bool>? reachable,
  }) {
    _$server = server;
    _$reachable?.removeListener(_onReachable);
    _$reachable = reachable?..addListener(_onReachable);
    unawaited(_sendUnsent().then((_) => _read()));
  }

  void _onReachable() {
    if (_$reachable?.value ?? false) unawaited(_sendUnsent());
  }

  /// Takes every `notify_settings` update [engine] commits as the account's
  /// settings; the returned function stops it.
  void Function() follow(SyncEngine engine) {
    _$stopFollowing?.call();
    final stop = engine.followCommits((commit) {
      for (final update in commit.updates) {
        if (update case SyncUpdate$NotifySettings(:final settings)) {
          _takeServers(settings);
        }
      }
    });
    return _$stopFollowing = stop;
  }

  // --- The account's part -------------------------------------------------------

  /// Sets [kind]'s settings: on the device at once, then on the server.
  Future<void> setKind(ChatKind kind, KindNotifySettings settings) async {
    _setAccount(_$value.value.account.withKind(kind, settings));
    if (_unsent.add(kind)) unawaited(_writeUnsent());
    await _send(kind);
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
    // Each kind is the user's until the server has the reset.
    _unsent.addAll(ChatKind.values);
    await Future.wait([
      _storage.remove(namespace, _deviceKey),
      _writeAccount(_defaults.account),
      _writeUnsent(),
      if (_$server case final server?) _reset(server),
    ]);
  }

  // --- The server's part ----------------------------------------------------------

  // Asks the server for the settings; a failure leaves the device's copy.
  Future<void> _read() async {
    final server = _$server;
    if (server == null || _$disposed) return;
    try {
      _takeServers(await server.get());
    } on Object catch (error, stackTrace) {
      l.w('The notification settings read failed: $error', stackTrace);
    }
  }

  Future<void> _sendUnsent() => Future.wait([..._unsent.map(_send)]);

  // Sends [kind]'s setting until the server has the last one the user made:
  // one call at a time, so a burst of taps ends at the last tap.
  Future<void> _send(ChatKind kind) async {
    final server = _$server;
    if (server == null || !_$sending.add(kind)) return;
    try {
      while (_unsent.contains(kind) && !_$disposed) {
        final sent = _$value.value.forKind(kind);
        try {
          final answer = await server.set(kind, sent);
          if (_$disposed) return;
          if (_$value.value.forKind(kind) == sent) _settled({kind});
          _takeServers(answer);
        } on NotifySettingsUnreachable catch (error, stackTrace) {
          l.w('The notification settings wait to be sent: $error', stackTrace);
          return;
        } on Object catch (error, stackTrace) {
          l.w('The notification settings were refused: $error', stackTrace);
          if (_$disposed || _$value.value.forKind(kind) != sent) continue;
          _settled({kind});
          await _read();
        }
      }
    } finally {
      _$sending.remove(kind);
    }
  }

  Future<void> _reset(NotifySettingsServer server) async {
    try {
      final answer = await server.reset();
      if (_$disposed) return;
      // What was changed since is on its way of its own.
      _settled({
        for (final kind in ChatKind.values)
          if (_$value.value.forKind(kind) == _defaults.forKind(kind)) kind,
      });
      _takeServers(answer);
    } on NotifySettingsUnreachable catch (error, stackTrace) {
      l.w('The reset of the settings waits to be sent: $error', stackTrace);
    } on Object catch (error, stackTrace) {
      l.w('The reset of the settings was refused: $error', stackTrace);
      if (_$disposed) return;
      _settled(ChatKind.values.toSet());
      await _read();
    }
  }

  // The server's settings, but for the kinds the user changed since.
  void _takeServers(AccountNotifySettings settings) {
    if (_$disposed) return;
    var next = settings;
    for (final kind in _unsent) {
      next = next.withKind(kind, _$value.value.forKind(kind));
    }
    _setAccount(next);
  }

  // The server has answered for the last change of [kinds].
  void _settled(Set<ChatKind> kinds) {
    _unsent.removeAll(kinds);
    unawaited(_writeUnsent());
  }

  // --- Writing --------------------------------------------------------------------

  void _setAccount(AccountNotifySettings account) {
    if (account == _$value.value.account) return;
    _$value.value = _$value.value.withAccount(account);
    unawaited(_writeAccount(account));
  }

  Future<void> _writeAccount(AccountNotifySettings account) =>
      _write(_accountKey, _accountCodec.encode(account));

  // The kinds' names, comma-separated; no record when there are none.
  Future<void> _writeUnsent() => switch (_unsent.map(
    NotifySettingsCodec.kindName,
  )) {
    final names when names.isEmpty => _storage.remove(namespace, _unsentKey),
    final names => _write(_unsentKey, names.join(',')),
  };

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

  /// Stops following and frees the value.
  void dispose() {
    _$disposed = true;
    _$reachable?.removeListener(_onReachable);
    _$stopFollowing?.call();
    _$value.dispose();
  }
}
