import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// An Android notification channel the notices post on.
///
/// One per kind of chat (`private`, `groups`, `channels`) for a notice that
/// alerts as the system does, one per kind and in-app settings for a notice
/// posted while the app is in front (`private_ia_s1v0p1`: a channel keeps
/// the sound it was made with, so a change of the settings is a new
/// channel), and `other` for the summary. A sound the user chose is part of
/// the id for the same reason: `private_t1b2c3d` plays a tone, `private_s0`
/// nothing.
@immutable
final class NoticeChannel {
  const NoticeChannel._({
    required this.id,
    required this.name,
    required this.importance,
    this.sound = true,
    this.vibrate = true,
    this.tone,
  });

  /// [kind]'s channel for a notice that alerts as the system does, with
  /// [tone] for its sound where one was chosen, without [sound] with none.
  factory NoticeChannel.system(
    ChatKind kind,
    NoticeStrings strings, {
    bool sound = true,
    Uri? tone,
  }) => NoticeChannel._(
    id: '${_base(kind)}${sound ? _toned(tone) : '_s0'}',
    name: _name(kind, strings),
    importance: Importance.high,
    sound: sound,
    tone: sound ? tone : null,
  );

  /// [kind]'s channel for a notice posted while the app is in front,
  /// alerting by the in-app settings, its sound [tone] where one was chosen.
  factory NoticeChannel.inApp(
    ChatKind kind,
    NoticeStrings strings, {
    required bool sound,
    required bool vibrate,
    required bool preview,
    Uri? tone,
  }) {
    String flag({required bool on}) => on ? '1' : '0';
    return NoticeChannel._(
      id:
          '${_base(kind)}_ia_s${flag(on: sound)}v${flag(on: vibrate)}'
          'p${flag(on: preview)}${sound ? _toned(tone) : ''}',
      name: '${strings.inApp}: ${_name(kind, strings)}',
      importance: switch ((preview, sound || vibrate)) {
        (true, _) => Importance.high,
        (false, true) => Importance.defaultImportance,
        (false, false) => Importance.low,
      },
      sound: sound,
      vibrate: vibrate,
      tone: sound ? tone : null,
    );
  }

  // The same at every launch, unlike a hash code.
  static String _toned(Uri? tone) => tone == null
      ? ''
      : '_t${'$tone'.codeUnits.fold(0x811c9dc5, (hash, unit) => ((hash ^ unit) * 0x01000193) & 0x7fffffff).toRadixString(16)}';

  /// The summary's channel: it never alerts.
  factory NoticeChannel.other(NoticeStrings strings) => NoticeChannel._(
    id: 'other',
    name: strings.other,
    importance: Importance.low,
    sound: false,
    vibrate: false,
  );

  static String _base(ChatKind kind) => switch (kind) {
    ChatKind.direct => 'private',
    ChatKind.group => 'groups',
    ChatKind.channel => 'channels',
  };

  static String _name(ChatKind kind, NoticeStrings strings) => switch (kind) {
    ChatKind.direct => strings.privateChats,
    ChatKind.group => strings.groups,
    ChatKind.channel => strings.channels,
  };

  /// The channel's id, which its settings are part of.
  final String id;

  /// The name the system's settings show.
  final String name;

  /// How much a notice on it may interrupt.
  final Importance importance;

  /// Whether it plays the sound.
  final bool sound;

  /// Whether it vibrates.
  final bool vibrate;

  /// The sound it plays, as the system names it; null for the device's own.
  final Uri? tone;
}

/// The channels made on the device: each once a run, before the first
/// notice on it. The system keeps a channel it has as the user set it.
final class NoticeChannels {
  /// The channels made through the plugin.
  NoticeChannels(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;
  final Set<String> _$made = {};

  /// Makes [channel] unless this run did.
  Future<void> make(NoticeChannel channel) async {
    if (!_$made.add(channel.id)) return;
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            channel.id,
            channel.name,
            importance: channel.importance,
            playSound: channel.sound,
            sound: switch (channel.tone) {
              final tone? => UriAndroidNotificationSound('$tone'),
              null => null,
            },
            enableVibration: channel.vibrate,
          ),
        );
  }
}
