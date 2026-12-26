import 'package:meta/meta.dart';

/// A moment of a local play at which a message can count as opened.
enum ContentOpenedMoment {
  /// The user asked to play it, before anything was downloaded.
  asked,

  /// It first sounded or moved.
  playing,

  /// Its position first moved on.
  progressed,
}

/// When a message whose media is played here counts as opened, and when the
/// device shows it.
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Counts as opened | when asked | when playing | when playing | on the first progress |
/// | Shown | at once | at once | at once | when the server confirms |
/// | Other copies of the same media | — | — | opened too | — |
///
/// A platform value is a preset, never a fork: a host with another rule
/// gives its own.
@immutable
final class ContentOpenedPolicy {
  /// A policy that opens at [moment].
  const ContentOpenedPolicy({
    required this.moment,
    this.showsAtOnce = true,
    this.opensCopies = false,
  });

  /// See the table.
  static const ContentOpenedPolicy android = ContentOpenedPolicy(
    moment: ContentOpenedMoment.asked,
  );

  /// See the table.
  static const ContentOpenedPolicy ios = ContentOpenedPolicy(
    moment: ContentOpenedMoment.playing,
  );

  /// See the table.
  static const ContentOpenedPolicy desktop = ContentOpenedPolicy(
    moment: ContentOpenedMoment.playing,
    opensCopies: true,
  );

  /// See the table.
  static const ContentOpenedPolicy web = ContentOpenedPolicy(
    moment: ContentOpenedMoment.progressed,
    showsAtOnce: false,
  );

  /// The moment that opens the message. A later one opens it too when this
  /// one was not told.
  final ContentOpenedMoment moment;

  /// Whether the device marks the message before the server confirms.
  final bool showsAtOnce;

  /// Whether the other messages with the same media are opened with it.
  final bool opensCopies;
}
