import 'package:flutter/foundation.dart';

/// What was sent, as a flight goes.
enum SendFlightKind {
  /// A message of text only. No stock part flies one: it is here for a host's
  /// own.
  text,

  /// Photos, videos and what else has a cell.
  media,

  /// A recorded voice message.
  voice,

  /// A recorded round video.
  round,
}

/// Where a flight goes while the list is still on its way to its end.
enum SendFlightAim {
  /// To the row as it is drawn, wherever that is now.
  row,

  /// To where the row comes to rest.
  place,
}

/// Where the list was as something was sent, and how far its row has to come.
@immutable
final class SendFlightDistance {
  /// Creates a distance.
  const SendFlightDistance({
    required this.isAtEnd,
    this.left = 0,
    this.row = 0,
    this.list = 0,
  });

  /// At the end of the list, with nothing to come.
  static const SendFlightDistance none = SendFlightDistance(isAtEnd: true);

  /// Whether the list showed its newest message as it was sent.
  final bool isAtEnd;

  /// How far below its place the row is: the height of all the rows that come
  /// with it.
  final double left;

  /// The height of the row.
  final double row;

  /// The height of the list.
  final double list;

  @override
  bool operator ==(Object other) =>
      other is SendFlightDistance &&
      other.isAtEnd == isAtEnd &&
      other.left == left &&
      other.row == row &&
      other.list == list;

  @override
  int get hashCode => Object.hash(isAtEnd, left, row, list);

  @override
  String toString() =>
      'SendFlightDistance(left: $left, row: $row, list: $list, '
      'isAtEnd: $isAtEnd)';
}

/// From how far something flies.
@immutable
sealed class SendFlightReach {
  const SendFlightReach._();

  /// Never.
  const factory SendFlightReach.never() = SendFlightReach$Never;

  /// From however far.
  const factory SendFlightReach.always() = SendFlightReach$Always;

  /// Only where the list was at its end.
  const factory SendFlightReach.atEnd() = SendFlightReach$AtEnd;

  /// While the row has less than [count] heights of its own to come.
  const factory SendFlightReach.rows(double count) = SendFlightReach$Rows;

  /// While the row has less than [count] heights of the list to come.
  const factory SendFlightReach.lists(double count) = SendFlightReach$Lists;

  /// Whether [distance] is near enough.
  bool reaches(SendFlightDistance distance);
}

/// [SendFlightReach.never].
final class SendFlightReach$Never extends SendFlightReach {
  /// Creates it.
  const SendFlightReach$Never() : super._();

  @override
  bool reaches(SendFlightDistance distance) => false;
}

/// [SendFlightReach.always].
final class SendFlightReach$Always extends SendFlightReach {
  /// Creates it.
  const SendFlightReach$Always() : super._();

  @override
  bool reaches(SendFlightDistance distance) => true;
}

/// [SendFlightReach.atEnd].
final class SendFlightReach$AtEnd extends SendFlightReach {
  /// Creates it.
  const SendFlightReach$AtEnd() : super._();

  @override
  bool reaches(SendFlightDistance distance) => distance.isAtEnd;
}

/// [SendFlightReach.rows].
final class SendFlightReach$Rows extends SendFlightReach {
  /// Creates it.
  const SendFlightReach$Rows(this.count) : super._();

  /// How many heights of the row are too many.
  final double count;

  @override
  bool reaches(SendFlightDistance distance) =>
      distance.left.abs() < distance.row * count;

  @override
  bool operator ==(Object other) =>
      other is SendFlightReach$Rows && other.count == count;

  @override
  int get hashCode => Object.hash(SendFlightReach$Rows, count);
}

/// [SendFlightReach.lists].
final class SendFlightReach$Lists extends SendFlightReach {
  /// Creates it.
  const SendFlightReach$Lists(this.count) : super._();

  /// How many heights of the list are too many.
  final double count;

  @override
  bool reaches(SendFlightDistance distance) =>
      distance.left.abs() < distance.list * count;

  @override
  bool operator ==(Object other) =>
      other is SendFlightReach$Lists && other.count == count;

  @override
  int get hashCode => Object.hash(SendFlightReach$Lists, count);
}

/// From how far one kind flies, and where to.
@immutable
final class SendFlightRule {
  /// Creates a rule.
  const SendFlightRule(this.reach, {this.aim = SendFlightAim.place});

  /// From how far.
  final SendFlightReach reach;

  /// Where to while the list moves.
  final SendFlightAim aim;

  @override
  bool operator ==(Object other) =>
      other is SendFlightRule && other.reach == reach && other.aim == aim;

  @override
  int get hashCode => Object.hash(reach, aim);
}

/// What flies into its row when it is sent, by where the list is.
///
/// | | Android | iOS | Desktop | Web |
/// | --- | --- | --- | --- | --- |
/// | voice | under three heights of its row, to the row as it moves | at the end | never | never |
/// | round video | always | at the end | never | at the end |
/// | media | always | always | always | at the end |
/// | text | under one height of the list | at the end | always | at the end |
///
/// Whether a kind has a flight at all, its time and its curves are its own
/// part's (`MediaSendFlightPolicy`, the record control's style). This decides
/// between that flight and none. What does not fly shows in its row.
@immutable
final class SendFlightPolicy {
  /// Creates a policy.
  const SendFlightPolicy({
    required this.text,
    required this.media,
    required this.voice,
    required this.round,
  });

  /// Android.
  const SendFlightPolicy.android()
    : this(
        text: const SendFlightRule(SendFlightReach.lists(1)),
        media: const SendFlightRule(SendFlightReach.always()),
        voice: const SendFlightRule(
          SendFlightReach.rows(3),
          aim: SendFlightAim.row,
        ),
        round: const SendFlightRule(SendFlightReach.always()),
      );

  /// iOS.
  const SendFlightPolicy.ios()
    : this(
        text: const SendFlightRule(SendFlightReach.atEnd()),
        media: const SendFlightRule(SendFlightReach.always()),
        voice: const SendFlightRule(SendFlightReach.atEnd()),
        round: const SendFlightRule(SendFlightReach.atEnd()),
      );

  /// Desktop.
  const SendFlightPolicy.desktop()
    : this(
        text: const SendFlightRule(SendFlightReach.always()),
        media: const SendFlightRule(SendFlightReach.always()),
        voice: const SendFlightRule(SendFlightReach.never()),
        round: const SendFlightRule(SendFlightReach.never()),
      );

  /// The web, in a window of any size.
  const SendFlightPolicy.web()
    : this(
        text: const SendFlightRule(SendFlightReach.atEnd()),
        media: const SendFlightRule(SendFlightReach.atEnd()),
        voice: const SendFlightRule(SendFlightReach.never()),
        round: const SendFlightRule(SendFlightReach.atEnd()),
      );

  /// The one of [platform], the running one by default.
  factory SendFlightPolicy.platform({
    TargetPlatform? platform,
    bool isWeb = kIsWeb,
  }) => isWeb
      ? const SendFlightPolicy.web()
      : switch (platform ?? defaultTargetPlatform) {
          TargetPlatform.android ||
          TargetPlatform.fuchsia => const SendFlightPolicy.android(),
          TargetPlatform.iOS => const SendFlightPolicy.ios(),
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux => const SendFlightPolicy.desktop(),
        };

  /// A text.
  final SendFlightRule text;

  /// Media with a cell.
  final SendFlightRule media;

  /// A voice message.
  final SendFlightRule voice;

  /// A round video.
  final SendFlightRule round;

  /// The rule of [kind].
  SendFlightRule of(SendFlightKind kind) => switch (kind) {
    SendFlightKind.text => text,
    SendFlightKind.media => media,
    SendFlightKind.voice => voice,
    SendFlightKind.round => round,
  };

  /// A copy with the given rules replaced.
  SendFlightPolicy copyWith({
    SendFlightRule? text,
    SendFlightRule? media,
    SendFlightRule? voice,
    SendFlightRule? round,
  }) => SendFlightPolicy(
    text: text ?? this.text,
    media: media ?? this.media,
    voice: voice ?? this.voice,
    round: round ?? this.round,
  );

  @override
  bool operator ==(Object other) =>
      other is SendFlightPolicy &&
      other.text == text &&
      other.media == media &&
      other.voice == voice &&
      other.round == round;

  @override
  int get hashCode => Object.hash(text, media, voice, round);
}
