import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show PlayerStrings;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SoundKind;

/// One part of a line of the player bar. What it says in words is the skin's:
/// the names come from the facts, the rest from its strings.
@immutable
sealed class PlayerBarWord {
  const PlayerBarWord({this.isStrong = false});

  /// A name as the host gave it.
  const factory PlayerBarWord.name(String text, {bool isStrong}) =
      PlayerBarWord$Name;

  /// The user, as the sender.
  const factory PlayerBarWord.you({bool isStrong}) = PlayerBarWord$You;

  /// What kind of message it is.
  const factory PlayerBarWord.kind(SoundKind kind, {bool isStrong}) =
      PlayerBarWord$Kind;

  /// When it was sent.
  const factory PlayerBarWord.date(DateTime sentAt) = PlayerBarWord$Date;

  /// A track without a name.
  const factory PlayerBarWord.unknownTitle({bool isStrong}) =
      PlayerBarWord$UnknownTitle;

  /// A track whose performer is not known.
  const factory PlayerBarWord.unknownPerformer({bool isStrong}) =
      PlayerBarWord$UnknownPerformer;

  /// Where it is and how long it takes: it runs, so it is read while painting.
  const factory PlayerBarWord.time() = PlayerBarWord$Time;

  /// Whether it stands out in its line.
  final bool isStrong;

  /// The word as text, from the [strings] of the skin.
  ///
  /// [time] is the running time as the skin writes it, [now] the local time
  /// a date is told against, [use24h] the device's setting.
  String say(
    PlayerStrings strings, {
    required DateTime now,
    required bool use24h,
    required String time,
  }) => switch (this) {
    PlayerBarWord$Name(:final text) => text,
    PlayerBarWord$You() => strings.you,
    PlayerBarWord$Kind(:final kind) =>
      kind == SoundKind.roundMessage ? strings.roundKind : strings.voiceKind,
    PlayerBarWord$Date(:final sentAt) => strings.sentAt(
      sentAt,
      now: now,
      use24h: use24h,
    ),
    PlayerBarWord$UnknownTitle() => strings.unknownTitle,
    PlayerBarWord$UnknownPerformer() => strings.unknownPerformer,
    PlayerBarWord$Time() => time,
  };

  Object? get _value => null;

  @override
  bool operator ==(Object other) =>
      other is PlayerBarWord &&
      other.runtimeType == runtimeType &&
      other.isStrong == isStrong &&
      other._value == _value;

  @override
  int get hashCode => Object.hash(runtimeType, isStrong, _value);

  @override
  String toString() => switch (this) {
    PlayerBarWord$Name(:final text) => text,
    PlayerBarWord$You() => 'you',
    PlayerBarWord$Kind(:final kind) => kind.name,
    PlayerBarWord$Date(:final sentAt) => '$sentAt',
    PlayerBarWord$UnknownTitle() => 'unknown title',
    PlayerBarWord$UnknownPerformer() => 'unknown performer',
    PlayerBarWord$Time() => 'time',
  };
}

/// See [PlayerBarWord.name].
final class PlayerBarWord$Name extends PlayerBarWord {
  /// The name [text].
  const PlayerBarWord$Name(this.text, {super.isStrong});

  /// The name.
  final String text;

  @override
  Object? get _value => text;
}

/// See [PlayerBarWord.you].
final class PlayerBarWord$You extends PlayerBarWord {
  /// The user.
  const PlayerBarWord$You({super.isStrong});
}

/// See [PlayerBarWord.kind].
final class PlayerBarWord$Kind extends PlayerBarWord {
  /// A message of [kind].
  const PlayerBarWord$Kind(this.kind, {super.isStrong});

  /// The kind.
  final SoundKind kind;

  @override
  Object? get _value => kind;
}

/// See [PlayerBarWord.date].
final class PlayerBarWord$Date extends PlayerBarWord {
  /// Sent at [sentAt].
  const PlayerBarWord$Date(this.sentAt);

  /// When it was sent.
  final DateTime sentAt;

  @override
  Object? get _value => sentAt;
}

/// See [PlayerBarWord.unknownTitle].
final class PlayerBarWord$UnknownTitle extends PlayerBarWord {
  /// A track without a name.
  const PlayerBarWord$UnknownTitle({super.isStrong});
}

/// See [PlayerBarWord.unknownPerformer].
final class PlayerBarWord$UnknownPerformer extends PlayerBarWord {
  /// A track whose performer is not known.
  const PlayerBarWord$UnknownPerformer({super.isStrong});
}

/// See [PlayerBarWord.time].
final class PlayerBarWord$Time extends PlayerBarWord {
  /// The running time.
  const PlayerBarWord$Time();
}

/// One line of the player bar.
@immutable
final class PlayerBarLine {
  /// A line of [words] with [separator] between them.
  const PlayerBarLine(
    this.words, {
    this.separator = ' ',
    this.cutsMiddle = false,
  });

  /// What it says, in order.
  final List<PlayerBarWord> words;

  /// What stands between two words.
  final String separator;

  /// Whether a line too long for the bar loses its middle instead of its end.
  final bool cutsMiddle;

  @override
  bool operator ==(Object other) =>
      other is PlayerBarLine &&
      listEquals(other.words, words) &&
      other.separator == separator &&
      other.cutsMiddle == cutsMiddle;

  @override
  int get hashCode => Object.hash(Object.hashAll(words), separator, cutsMiddle);

  @override
  String toString() => 'PlayerBarLine($words, $separator, $cutsMiddle)';
}

/// What the player bar says of an item.
@immutable
final class PlayerBarText {
  /// The [lines], the title first.
  const PlayerBarText(this.lines, {this.hasTimeAside = false});

  /// The lines, one or two.
  final List<PlayerBarLine> lines;

  /// Whether the running time stands beside them, on its own.
  final bool hasTimeAside;

  @override
  bool operator ==(Object other) =>
      other is PlayerBarText &&
      listEquals(other.lines, lines) &&
      other.hasTimeAside == hasTimeAside;

  @override
  int get hashCode => Object.hash(Object.hashAll(lines), hasTimeAside);

  @override
  String toString() => 'PlayerBarText($lines, aside: $hasTimeAside)';
}

/// How the player bar names an item. A host with its own wording implements
/// this and gives it to a `PlayerBarKindRule`.
abstract interface class PlayerBarTextRule {
  /// What the bar says of an item of [kind], from what is known of it.
  PlayerBarText textOf(SoundKind kind, PlayerBarFacts facts);
}

/// The sender and the date in one line, cut in the middle; a track as its
/// performer and its title.
final class PlayerBarTextRule$Android implements PlayerBarTextRule {
  /// The rule.
  const PlayerBarTextRule$Android();

  @override
  PlayerBarText textOf(SoundKind kind, PlayerBarFacts facts) =>
      kind == SoundKind.music
      ? PlayerBarText([
          PlayerBarLine([
            _performerOf(facts, isStrong: true),
            _titleOf(facts),
          ], separator: ' - '),
        ])
      : PlayerBarText([
          PlayerBarLine([
            _senderOf(kind, facts),
            ?_dateOf(facts),
          ], cutsMiddle: true),
        ]);
}

/// Two lines: the sender over the group or the kind of message; a track over
/// its performer.
final class PlayerBarTextRule$Ios implements PlayerBarTextRule {
  /// The rule.
  const PlayerBarTextRule$Ios();

  @override
  PlayerBarText textOf(SoundKind kind, PlayerBarFacts facts) =>
      kind == SoundKind.music
      ? PlayerBarText([
          PlayerBarLine([_titleOf(facts)], cutsMiddle: true),
          PlayerBarLine([_performerOf(facts)]),
        ])
      : PlayerBarText([
          PlayerBarLine([
            _nameOf(facts.sender) ?? PlayerBarWord.kind(kind),
          ], cutsMiddle: true),
          if (_under(kind, facts) case final word?) PlayerBarLine([word]),
        ]);

  // The second line never repeats the first.
  static PlayerBarWord? _under(SoundKind kind, PlayerBarFacts facts) {
    final PlayerBarFacts(:sender, :group) = facts;
    if (group != null && group != sender) return PlayerBarWord.name(group);
    if (group != null && kind == SoundKind.roundMessage) return _dateOf(facts);
    return sender == null ? null : PlayerBarWord.kind(kind);
  }
}

/// One line with the time beside it; a track without a name goes by its file.
final class PlayerBarTextRule$Desktop implements PlayerBarTextRule {
  /// The rule.
  const PlayerBarTextRule$Desktop();

  @override
  PlayerBarText textOf(SoundKind kind, PlayerBarFacts facts) =>
      kind == SoundKind.music
      ? PlayerBarText([
          if (_nameOf(facts.performer, isStrong: true) case final performer?)
            PlayerBarLine([performer, _fileTitleOf(facts)], separator: ' – ')
          else
            PlayerBarLine([_fileTitleOf(facts, isStrong: true)]),
        ], hasTimeAside: true)
      : PlayerBarText([
          PlayerBarLine([_senderOf(kind, facts), ?_dateOf(facts)]),
        ], hasTimeAside: true);
}

/// Two lines, the running time first in the lower one.
final class PlayerBarTextRule$Web implements PlayerBarTextRule {
  /// The rule.
  const PlayerBarTextRule$Web();

  @override
  PlayerBarText textOf(SoundKind kind, PlayerBarFacts facts) =>
      kind == SoundKind.music
      ? PlayerBarText([
          PlayerBarLine([_fileTitleOf(facts)]),
          PlayerBarLine([
            const PlayerBarWord.time(),
            _performerOf(facts),
          ], separator: ' • '),
        ])
      : PlayerBarText([
          PlayerBarLine([_nameOf(facts.sender) ?? PlayerBarWord.kind(kind)]),
          PlayerBarLine([
            const PlayerBarWord.time(),
            ?_dateOf(facts),
          ], separator: ' • '),
        ]);
}

PlayerBarWord _senderOf(SoundKind kind, PlayerBarFacts facts) => facts.isOwn
    ? const PlayerBarWord.you(isStrong: true)
    : _nameOf(facts.sender, isStrong: true) ??
          PlayerBarWord.kind(kind, isStrong: true);

PlayerBarWord? _dateOf(PlayerBarFacts facts) => switch (facts.sentAt) {
  final sentAt? => PlayerBarWord.date(sentAt),
  null => null,
};

PlayerBarWord? _nameOf(String? text, {bool isStrong = false}) => switch (text) {
  final text? => PlayerBarWord.name(text, isStrong: isStrong),
  null => null,
};

PlayerBarWord _titleOf(PlayerBarFacts facts) =>
    _nameOf(facts.title) ?? const PlayerBarWord.unknownTitle();

PlayerBarWord _fileTitleOf(PlayerBarFacts facts, {bool isStrong = false}) =>
    _nameOf(facts.title ?? facts.fileName, isStrong: isStrong) ??
    PlayerBarWord.unknownTitle(isStrong: isStrong);

PlayerBarWord _performerOf(PlayerBarFacts facts, {bool isStrong = false}) =>
    _nameOf(facts.performer, isStrong: isStrong) ??
    PlayerBarWord.unknownPerformer(isStrong: isStrong);
