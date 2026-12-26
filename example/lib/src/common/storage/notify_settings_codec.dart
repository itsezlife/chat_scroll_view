import 'dart:convert';

import 'package:content_model/content_model.dart';

/// [AccountNotifySettings] ↔ the object the server's settings RPCs answer
/// and its `notify_settings` update carries.
///
/// ```json
/// {
///   "direct":  {"muted_until": null,       "preview": true},
///   "group":   {"muted_until": 4102444800, "preview": true},
///   "channel": {"muted_until": null,       "preview": false}
/// }
/// ```
///
/// `muted_until` is Unix seconds or null (on); a kind that is absent reads
/// as on with preview. A value that is not such an object, or a field of
/// another type, throws a [FormatException] naming it.
///
/// Fused with `json` it is the text a store keeps.
final class NotifySettingsCodec extends Codec<AccountNotifySettings, Object?> {
  /// Creates the codec.
  const NotifySettingsCodec();

  /// The wire name of [kind].
  static String kindName(ChatKind kind) => switch (kind) {
    ChatKind.direct => _Key.direct,
    ChatKind.group => _Key.group,
    ChatKind.channel => _Key.channel,
  };

  /// One kind's object.
  static Map<String, Object?> kindOf(KindNotifySettings settings) => {
    _Key.mutedUntil: switch (settings.mute.until) {
      final until? => until.millisecondsSinceEpoch ~/ 1000,
      null => null,
    },
    _Key.preview: settings.preview,
  };

  @override
  Converter<AccountNotifySettings, Object?> get encoder => const _Encoder();

  @override
  Converter<Object?, AccountNotifySettings> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String direct = 'direct';
  static const String group = 'group';
  static const String channel = 'channel';
  static const String mutedUntil = 'muted_until';
  static const String preview = 'preview';
}

final class _Encoder extends Converter<AccountNotifySettings, Object?> {
  const _Encoder();

  @override
  Map<String, Object?> convert(AccountNotifySettings input) => {
    for (final kind in ChatKind.values)
      NotifySettingsCodec.kindName(kind): NotifySettingsCodec.kindOf(
        input.forKind(kind),
      ),
  };
}

final class _Decoder extends Converter<Object?, AccountNotifySettings> {
  const _Decoder();

  @override
  AccountNotifySettings convert(Object? input) => switch (input) {
    final Map<Object?, Object?> kinds => AccountNotifySettings(
      direct: _kind(kinds, _Key.direct),
      group: _kind(kinds, _Key.group),
      channel: _kind(kinds, _Key.channel),
    ),
    _ => throw const FormatException('Notification settings: not an object'),
  };

  static KindNotifySettings _kind(Map<Object?, Object?> input, String key) {
    final Map<Object?, Object?> value;
    switch (input[key]) {
      case null:
        return KindNotifySettings.standard;
      case final Map<Object?, Object?> map:
        value = map;
      case _:
        throw FormatException('"$key" is not an object', input);
    }
    final mute = switch (value[_Key.mutedUntil]) {
      null => const ChatMute.off(),
      final num seconds => ChatMute.until(
        DateTime.fromMillisecondsSinceEpoch(
          seconds.toInt() * 1000,
          isUtc: true,
        ),
      ),
      _ => throw FormatException('"$key.${_Key.mutedUntil}" is not a number'),
    };
    final preview = switch (value[_Key.preview]) {
      null => true,
      final bool preview => preview,
      _ => throw FormatException('"$key.${_Key.preview}" is not a bool'),
    };
    return KindNotifySettings(mute: mute, preview: preview);
  }
}

/// The device's part of the notification settings ↔ the JSON the
/// key-value store keeps.
///
/// ```json
/// {"sound": true, "vibrate": false, "preview": true, "inChatSound": true,
///  "badgeMuted": false, "badgeMessages": true}
/// ```
///
/// A field that is absent keeps [defaults]'.
final class DeviceNotifySettingsCodec {
  /// The codec filling gaps from [defaults].
  const DeviceNotifySettingsCodec(this.defaults);

  /// The policy's defaults.
  final NotificationSettings defaults;

  /// [settings]' device part as JSON.
  String encode(NotificationSettings settings) => jsonEncode({
    'sound': settings.inApp.sound,
    'vibrate': settings.inApp.vibrate,
    'preview': settings.inApp.preview,
    'inChatSound': settings.inChatSound,
    'badgeMuted': settings.badge.includeMuted,
    'badgeMessages': settings.badge.countMessages,
  });

  /// [defaults] with the device part [source] keeps.
  NotificationSettings decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Not JSON: ${error.message}', source);
    }
    final json = switch (decoded) {
      final Map<String, Object?> map => map,
      _ => throw FormatException('Expected a JSON object', source),
    };
    bool read(String key, {required bool fallback}) => switch (json[key]) {
      null => fallback,
      final bool value => value,
      _ => throw FormatException('"$key" is not a bool', source),
    };
    final inApp = defaults.inApp;
    final badge = defaults.badge;
    return defaults.withDevice(
      inApp: InAppNotifySettings(
        sound: read('sound', fallback: inApp.sound),
        vibrate: read('vibrate', fallback: inApp.vibrate),
        preview: read('preview', fallback: inApp.preview),
      ),
      inChatSound: read('inChatSound', fallback: defaults.inChatSound),
      badge: BadgeSettings(
        includeMuted: read('badgeMuted', fallback: badge.includeMuted),
        countMessages: read('badgeMessages', fallback: badge.countMessages),
      ),
    );
  }
}
