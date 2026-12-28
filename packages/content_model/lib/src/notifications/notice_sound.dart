import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// The host's key of one tone in its catalogue: any non-empty string that
/// stays the same across launches. Nothing here reads it.
extension type const NoticeToneId(String value) implements String {}

/// How a notice sounds: a choice of the user's, for a chat or for a kind of
/// chat.
///
/// | Choice | What sounds |
/// | --- | --- |
/// | [NoticeSound.standard] | the app's own notification sound |
/// | [NoticeSound.none] | nothing |
/// | [NoticeSound.tone] | one tone of the host's catalogue |
///
/// A [volume] of null leaves the loudness to whatever plays it.
@immutable
sealed class NoticeSound {
  const NoticeSound._();

  /// The app's own notification sound, at [volume] of 0 to 1 when given.
  const factory NoticeSound.standard({double? volume}) = NoticeSound$Standard;

  /// No sound.
  const factory NoticeSound.none() = NoticeSound$None;

  /// The tone [id], at [volume] of 0 to 1 when given.
  const factory NoticeSound.tone(NoticeToneId id, {double? volume}) =
      NoticeSound$Tone;

  /// How loud it is against its file, 0 to 1, or null when not chosen.
  double? get volume;

  /// Whether nothing is heard: no sound was chosen, or its volume is 0.
  bool get isSilent => this is NoticeSound$None || volume == 0;

  /// This sound at [volume]; no sound has none.
  NoticeSound withVolume(double? volume) => switch (this) {
    NoticeSound$Standard() => NoticeSound.standard(volume: volume),
    NoticeSound$None() => this,
    NoticeSound$Tone(:final id) => NoticeSound.tone(id, volume: volume),
  };
}

/// See [NoticeSound.standard].
final class NoticeSound$Standard extends NoticeSound {
  /// The app's own notification sound.
  const NoticeSound$Standard({this.volume})
    : assert(
        volume == null || volume >= 0 && volume <= 1,
        'a volume is 0 to 1',
      ),
      super._();

  @override
  final double? volume;

  @override
  bool operator ==(Object other) =>
      other is NoticeSound$Standard && other.volume == volume;

  @override
  int get hashCode => Object.hash(NoticeSound$Standard, volume);

  @override
  String toString() => switch (volume) {
    null => 'NoticeSound.standard',
    final volume => 'NoticeSound.standard(volume: $volume)',
  };
}

/// See [NoticeSound.none].
final class NoticeSound$None extends NoticeSound {
  /// No sound.
  const NoticeSound$None() : super._();

  @override
  double? get volume => null;

  @override
  bool operator ==(Object other) => other is NoticeSound$None;

  @override
  int get hashCode => (NoticeSound$None).hashCode;

  @override
  String toString() => 'NoticeSound.none';
}

/// See [NoticeSound.tone].
final class NoticeSound$Tone extends NoticeSound {
  /// The tone [id].
  const NoticeSound$Tone(this.id, {this.volume})
    : assert(
        volume == null || volume >= 0 && volume <= 1,
        'a volume is 0 to 1',
      ),
      super._();

  /// The tone's key in the host's catalogue.
  final NoticeToneId id;

  @override
  final double? volume;

  @override
  bool operator ==(Object other) =>
      other is NoticeSound$Tone && other.id == id && other.volume == volume;

  @override
  int get hashCode => Object.hash(NoticeSound$Tone, id, volume);

  @override
  String toString() => switch (volume) {
    null => 'NoticeSound.tone($id)',
    final volume => 'NoticeSound.tone($id, volume: $volume)',
  };
}

/// The sounds the user chose for notices: one per kind of chat, and one for
/// each chat that has its own.
///
/// Where a host keeps them, on the device or on its server, is its own
/// matter; `NoticeSoundsCodec` writes and reads them.
@immutable
final class NoticeSounds {
  /// The sounds of [direct] chats, of [group]s and of [channel]s, and of the
  /// [chats] with a choice of their own.
  const NoticeSounds({
    this.direct = const NoticeSound.standard(),
    this.group = const NoticeSound.standard(),
    this.channel = const NoticeSound.standard(),
    this.chats = const {},
  });

  /// Private chats.
  final NoticeSound direct;

  /// Groups.
  final NoticeSound group;

  /// Channels.
  final NoticeSound channel;

  /// The chats with a choice of their own. Do not change the map.
  final Map<CachedChatId, NoticeSound> chats;

  /// The sound of [kind].
  NoticeSound forKind(ChatKind kind) => switch (kind) {
    ChatKind.direct => direct,
    ChatKind.group => group,
    ChatKind.channel => channel,
  };

  /// What [chat], a chat of [kind], sounds like: its own choice, else its
  /// kind's. A choice of its own with no volume takes the kind's volume.
  NoticeSound of(CachedChatId chat, ChatKind kind) {
    final ofKind = forKind(kind);
    return switch (chats[chat]) {
      null => ofKind,
      final own when own.volume == null => own.withVolume(ofKind.volume),
      final own => own,
    };
  }

  /// These with [sound] for [kind].
  NoticeSounds withKind(ChatKind kind, NoticeSound sound) => NoticeSounds(
    direct: kind == ChatKind.direct ? sound : direct,
    group: kind == ChatKind.group ? sound : group,
    channel: kind == ChatKind.channel ? sound : channel,
    chats: chats,
  );

  /// These with [sound] for [chat]; null takes its own choice away.
  NoticeSounds withChat(CachedChatId chat, NoticeSound? sound) => NoticeSounds(
    direct: direct,
    group: group,
    channel: channel,
    chats: Map.unmodifiable({
      for (final MapEntry(:key, :value) in chats.entries)
        if (key != chat) key: value,
      chat: ?sound,
    }),
  );

  @override
  bool operator ==(Object other) =>
      other is NoticeSounds &&
      other.direct == direct &&
      other.group == group &&
      other.channel == channel &&
      ValueEquality.maps(other.chats, chats);

  @override
  int get hashCode => Object.hash(
    direct,
    group,
    channel,
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in chats.entries)
        Object.hash(key, value),
    ]),
  );

  @override
  String toString() =>
      'NoticeSounds($direct, $group, $channel, ${chats.length} chats)';
}
