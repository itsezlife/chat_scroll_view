import 'dart:convert';

import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:content_model/content_model.dart';

/// The backend's push devices: `register_push_device` and
/// `unregister_push_device`, as the signed-in user.
final class BackendPushRegistry implements PushRegistry {
  /// The device RPCs over [transport].
  const BackendPushRegistry(this._transport);

  final BackendTransport _transport;

  @override
  Future<void> register(PushDevice device) =>
      _transport.rpc('register_push_device', {
        'p_device_id': device.deviceId,
        'p_platform': device.platform.value,
        'p_token': device.token,
        'p_key_id': base64Encode(device.keyId),
        'p_key': base64Encode(device.key),
        'p_locale': device.locale,
        'p_app_version': device.appVersion,
      });

  @override
  Future<void> unregister(String token) =>
      _transport.rpc('unregister_push_device', {'p_token': token});
}

/// Where a device's push token comes from: the push service's client
/// (Firebase Messaging), once the app has its configuration.
abstract interface class PushTokenSource {
  /// The platform the tokens are of.
  PushPlatform get platform;

  /// The token now, or null when the service gives none.
  Future<String?> token();

  /// Each new token after a refresh.
  Stream<String> get refreshes;
}

/// No push service: the build has no Firebase configuration yet, so the
/// device registers nothing and is never woken.
final class NoPushTokens implements PushTokenSource {
  /// The source with no tokens.
  const NoPushTokens();

  @override
  PushPlatform get platform => PushPlatform.android;

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get refreshes => const Stream.empty();
}

/// Registers the device for push: with [tokens]' token, [registry]
/// learns the install's id and payload key (made once, kept in [store]),
/// at each start and on every refresh. Without a token it does nothing.
final class PushRegistration {
  /// The registration of [tokens]' device with [registry].
  PushRegistration({
    required this.registry,
    required this.tokens,
    required this.store,
    this.locale,
  });

  /// The server side.
  final PushRegistry registry;

  /// The push service's tokens.
  final PushTokenSource tokens;

  /// Where the install's id and key are kept.
  // A secure store (Keychain shared with the service extension, Android
  // Keystore) replaces it when push lands on a device.
  final KeyValueStore store;

  /// The language of the fallback text.
  final String? locale;

  static const String _namespace = 'push_device';
  static const String _installKey = 'install';

  /// Registers now when a token exists; the returned function stops
  /// following refreshes.
  Future<void Function()> start() async {
    final subscription = tokens.refreshes.listen(_register);
    if (await tokens.token() case final token?) await _register(token);
    return subscription.cancel;
  }

  Future<void> _register(String token) async {
    final install = await _install();
    final key = base64Decode(install.key);
    await registry.register(
      PushDevice(
        deviceId: install.id,
        platform: tokens.platform,
        token: token,
        keyId: NoticePayloadCodec.keyIdOf(key),
        key: key,
        locale: locale,
      ),
    );
  }

  Future<({String id, String key})> _install() async {
    if (await store.read(_namespace, _installKey) case StoredValue(
      version: 1,
      :final value,
    )) {
      if (jsonDecode(value) case {
        'id': final String id,
        'key': final String key,
      }) {
        return (id: id, key: key);
      }
    }
    final key = NoticePayloadCodec.newKey();
    final id = base64UrlEncode(NoticePayloadCodec.newKey().sublist(0, 16));
    final install = (id: id, key: base64Encode(key));
    await store.write(
      _namespace,
      _installKey,
      StoredValue(jsonEncode({'id': id, 'key': install.key}), version: 1),
    );
    return install;
  }
}
