import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:content_model/content_model.dart';

/// The backend's push devices: `register_push_device` and
/// `unregister_push_device`, as the signed-in user.
final class PushRegistry$Supabase implements PushRegistry {
  /// The devices [_client] registers.
  const PushRegistry$Supabase(this._client);

  final BackendClient _client;

  @override
  Future<void> register(PushDevice device) => _client.registerPushDevice(
    deviceId: device.deviceId,
    platform: device.platform.value,
    token: device.token,
    keyId: base64Encode(device.keyId),
    key: base64Encode(device.key),
    locale: device.locale,
    appVersion: device.appVersion,
  );

  @override
  Future<void> unregister(String token) => _client.unregisterPushDevice(token);
}
