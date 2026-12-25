import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:content_model/content_model.dart';

/// The backend's push devices: `register_push_device` and
/// `unregister_push_device`, as the signed-in user.
final class PushRegistry$Supabase implements PushRegistry {
  /// The device RPCs over [transport].
  const PushRegistry$Supabase(this._transport);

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
