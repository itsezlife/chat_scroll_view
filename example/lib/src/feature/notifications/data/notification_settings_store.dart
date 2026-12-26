import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/common/storage/notify_settings_codec.dart';
import 'package:chat_scroll_view_example/src/common/util/server_return_watch.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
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
/// | how notices sound, per kind and per chat | the key-value store, for this account: its chats and its tones are named there | the user sets it here |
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
/// A read that fails leaves the copy the device keeps, and is made again once
/// the server is reached, unless it was refused. The calls go one after
/// another, so an older answer never comes over a newer change. The account's
/// part, what was not sent of it and the sounds are kept for one account
/// ([load]).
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
  static const String _ownerKey = 'owner';
  static const String _soundsKey = 'sounds';
  static const int _version = 1;
  static final Codec<AccountNotifySettings, String> _accountCodec =
      const NotifySettingsCodec().fuse(json);

  final KeyValueStore _storage;
  final NotificationSettings _defaults;
  final listen.ValueNotifier<NotificationSettings> _$value;
  NotifySettingsServer? _$server;
  ServerReturnWatch? _$returns;

  /// The kinds whose setting here is the user's and not yet the server's: no
  /// answer and no update of the server changes them.
  final Set<ChatKind> _unsent;

  /// The calls to the server under way, one after another.
  Future<void>? _$asking;

  /// Whether the server's settings are wanted and not answered yet.
  bool _$unread = false;

  /// Whether the unsent kinds are the user's reset, one call for all.
  bool _$resetting = false;
  bool _$disposed = false;
  void Function()? _$stopFollowing;

  /// The settings now, as the notifications model reads them.
  listen.ValueListenable<NotificationSettings> get value => _$value;

  /// [value] as a widget listens to it.
  foundation.ValueListenable<NotificationSettings> get settings =>
      ValueListenableBridge(_$value);

  /// The settings [storage] keeps, the gaps filled from [defaults] (the
  /// platform's preset); a record that does not read is the defaults'.
  ///
  /// The account's part is [account]'s alone: another one's is dropped, with
  /// what was not sent of it and its sounds. So is what was not sent by a build that did not
  /// say whose it was.
  static Future<NotificationSettingsStore> load(
    KeyValueStore storage, {
    required AccountCacheOwner account,
    required NotificationSettings defaults,
  }) async {
    var settings = defaults;
    final unsent = <ChatKind>{};
    AccountCacheOwner? previous;
    try {
      Future<String?> read(String key) async =>
          switch (await storage.read(namespace, key)) {
            StoredValue(version: _version, :final value) => value,
            _ => null,
          };
      final (device, kept, waiting, owner, sounds) = await (
        read(_deviceKey),
        read(_accountKey),
        read(_unsentKey),
        read(_ownerKey),
        read(_soundsKey),
      ).wait;
      if (owner != null) previous = AccountCacheOwner.tryParse(owner);
      final another = previous != null && !previous.sameLogAs(account);
      if (device case final value?) {
        settings = DeviceNotifySettingsCodec(defaults).decode(value);
      }
      if (sounds case final value? when previous != null && !another) {
        settings = settings.withDevice(sounds: _soundsOf(value));
      }
      if (kept case final value? when !another) {
        settings = settings.withAccount(_accountCodec.decode(value));
      }
      if (waiting case final value? when previous != null && !another) {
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
    final store = NotificationSettingsStore._(
      storage,
      defaults,
      settings,
      unsent,
    );
    final owner = account.withUserOf(previous);
    if (owner != previous) unawaited(store._own(owner));
    return store;
  }

  /// Reads and writes the account's part through [server] from now on: sends
  /// it what an earlier run could not, and asks it for the settings now
  /// (behind the caller: an answer replaces the copy the device kept).
  ///
  /// [reachable] says when a server that was not reached is worth asking
  /// again.
  void connect(
    NotifySettingsServer server, {
    foundation.ValueListenable<bool>? reachable,
  }) {
    _$server = server;
    _$returns?.dispose();
    _$returns = ServerReturnWatch(reachable, () => unawaited(_ask()));
    _$unread = true;
    unawaited(_ask());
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
    await _ask();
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

  /// Sets how notices sound.
  Future<void> setSounds(NoticeSounds sounds) async {
    if (sounds == _$value.value.sounds) return;
    _$value.value = _$value.value.withDevice(sounds: sounds);
    await _writeSounds();
  }

  /// Puts every setting back: the device's to the platform's defaults, the
  /// account's to on with preview (on the server too).
  Future<void> reset() async {
    _$value.value = _defaults;
    // Each kind is the user's until the server has the reset.
    _unsent.addAll(ChatKind.values);
    _$resetting = _$server != null;
    await Future.wait([
      _storage.remove(namespace, _deviceKey),
      _writeSounds(),
      _writeAccount(_defaults.account),
      _writeUnsent(),
      _ask(),
    ]);
  }

  // --- The server's part ----------------------------------------------------------

  // Asks the server for what is wanted of it, one call at a time: an answer
  // carries every kind, so answers out of order would undo a newer change.
  Future<void> _ask() => _$asking ??= Future.microtask(_askAll);

  // The user's changes before a read: a read is only as new as its answer.
  // What the server was not reached for stays wanted.
  Future<void> _askAll() async {
    try {
      while (true) {
        final server = _$server;
        if (server == null || _$disposed) return;
        if (_$resetting) {
          await _reset(server);
        } else if (_unsent.firstOrNull case final kind?) {
          await _send(server, kind);
        } else if (_$unread) {
          await _read(server);
        } else {
          return;
        }
      }
    } on NotifySettingsUnreachable catch (error, stackTrace) {
      l.w('The notification settings wait for the server: $error', stackTrace);
    } finally {
      _$asking = null;
      _$resetting = false;
    }
  }

  Future<void> _read(NotifySettingsServer server) async {
    try {
      final answer = await server.get();
      _$unread = false;
      _takeServers(answer);
    } on NotifySettingsUnreachable {
      rethrow;
    } on Object catch (error, stackTrace) {
      l.w('The notification settings were not told: $error', stackTrace);
      _$unread = false;
    }
  }

  // One the user changed meanwhile stays unsent, so a burst of taps ends at
  // the last one.
  Future<void> _send(NotifySettingsServer server, ChatKind kind) async {
    final sent = _$value.value.forKind(kind);
    Set<ChatKind> settled() => {
      if (!_$disposed && _$value.value.forKind(kind) == sent) kind,
    };
    try {
      final answer = await server.set(kind, sent);
      _settled(settled());
      _takeServers(answer);
    } on NotifySettingsUnreachable {
      rethrow;
    } on Object catch (error, stackTrace) {
      l.w('The notification settings were refused: $error', stackTrace);
      _settled(settled());
      _$unread = true;
    }
  }

  Future<void> _reset(NotifySettingsServer server) async {
    // What was changed since is on its way of its own.
    Set<ChatKind> settled() => {
      if (!_$disposed)
        for (final kind in ChatKind.values)
          if (_$value.value.forKind(kind) == _defaults.forKind(kind)) kind,
    };
    try {
      final answer = await server.reset();
      _settled(settled());
      _takeServers(answer);
    } on NotifySettingsUnreachable {
      rethrow;
    } on Object catch (error, stackTrace) {
      l.w('The reset of the settings was refused: $error', stackTrace);
      _settled(settled());
      _$unread = true;
    } finally {
      _$resetting = false;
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
    if (kinds.isEmpty) return;
    _unsent.removeAll(kinds);
    unawaited(_writeUnsent());
  }

  Future<void> _writeSounds() => _write(
    _soundsKey,
    jsonEncode(const NoticeSoundsCodec().encode(_$value.value.sounds)),
  );

  // A record that does not read is the app's own sound, and costs the other
  // records nothing.
  static NoticeSounds _soundsOf(String record) {
    try {
      return switch (jsonDecode(record)) {
        final Map<String, Object?> record => const NoticeSoundsCodec().decode(
          record,
        ),
        _ => throw const FormatException('Notice sounds: not an object'),
      };
    } on FormatException catch (error, stackTrace) {
      l.w('The chosen sounds did not read: $error', stackTrace);
      return const NoticeSounds();
    }
  }

  // --- Writing --------------------------------------------------------------------

  // The records are [owner]'s from now on: what they hold is what was taken of
  // them, and the owner's name goes in last.
  Future<void> _own(AccountCacheOwner owner) async {
    await _writeUnsent();
    await _writeAccount(_$value.value.account);
    await _writeSounds();
    await _write(_ownerKey, owner.text);
  }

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
    _$returns?.dispose();
    _$stopFollowing?.call();
    _$value.dispose();
  }
}
