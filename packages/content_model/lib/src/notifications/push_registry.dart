import 'dart:typed_data';

import 'package:meta/meta.dart';

/// The push service a device's token belongs to.
enum PushPlatform {
  /// Android, through FCM.
  android('android'),

  /// iOS, through FCM to APNs.
  ios('ios');

  const PushPlatform(this.value);

  /// The stable string the server stores.
  final String value;
}

/// A device that can be woken by a push, as the server registers it.
@immutable
final class PushDevice {
  /// The install [deviceId] (made once per install, kept with the key),
  /// reached at [token] on [platform], whose pushes are sealed with [key]
  /// (32 bytes, AES-256) named by [keyId] (8 bytes the device picks);
  /// [locale] is the language of the fallback text, [appVersion] the
  /// build's.
  PushDevice({
    required this.deviceId,
    required this.platform,
    required this.token,
    required Uint8List keyId,
    required Uint8List key,
    this.locale,
    this.appVersion,
  }) : keyId = Uint8List.fromList(keyId),
       key = Uint8List.fromList(key) {
    if (key.length != 32) {
      throw ArgumentError.value(key.length, 'key', 'must be 32 bytes');
    }
    if (keyId.length != 8) {
      throw ArgumentError.value(keyId.length, 'keyId', 'must be 8 bytes');
    }
  }

  /// The install's own id: the server keeps one row per install.
  final String deviceId;

  /// The push service.
  final PushPlatform platform;

  /// The service's token for the device.
  final String token;

  /// The id of [key], sent beside every sealed payload.
  final Uint8List keyId;

  /// The device's payload key. Never logged.
  final Uint8List key;

  /// The device's language, as a BCP 47 tag, when known.
  final String? locale;

  /// The app's version, when known.
  final String? appVersion;

  @override
  bool operator ==(Object other) =>
      other is PushDevice &&
      other.deviceId == deviceId &&
      other.platform == platform &&
      other.token == token &&
      _same(other.keyId, keyId) &&
      _same(other.key, key) &&
      other.locale == locale &&
      other.appVersion == appVersion;

  @override
  int get hashCode => Object.hash(
    deviceId,
    platform,
    token,
    Object.hashAll(keyId),
    Object.hashAll(key),
    locale,
    appVersion,
  );

  static bool _same(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // Neither the token nor the key: a device may be logged.
  @override
  String toString() => 'PushDevice(${platform.value})';
}

/// The server side of push: which devices of the signed-in user may be
/// woken, and with which key.
///
/// [register] is idempotent (an upsert by [PushDevice.deviceId]: an
/// install signed in as another user moves to them, a token another
/// install held moves to this one); [unregister] of an unknown token does
/// nothing.
abstract interface class PushRegistry {
  /// Registers [device] for the signed-in user.
  Future<void> register(PushDevice device);

  /// Forgets the device of [token].
  Future<void> unregister(String token);
}
