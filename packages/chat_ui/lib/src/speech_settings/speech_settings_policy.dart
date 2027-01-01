import 'package:flutter/foundation.dart';

/// The rules of the speech settings.
///
/// The same on every platform: one form of each rule is what the platforms
/// have in common, or the one that leaves the user more to decide.
@immutable
final class SpeechSettingsPolicy {
  /// The rules, each of which a host may change.
  const SpeechSettingsPolicy({
    this.choosesAbsent = true,
    this.pausesDownloads = true,
    this.deletesOne = true,
    this.asksToDelete = true,
    this.namesAtMost = 6,
    this.repeatAfter = const Duration(milliseconds: 300),
  });

  /// Whether a tap on a language without its model chooses it at once, and not
  /// only fetches it.
  final bool choosesAbsent;

  /// Whether a download can be paused.
  final bool pausesDownloads;

  /// Whether one language can be deleted, and not only all of them.
  final bool deletesOne;

  /// Whether the user is asked before something is deleted.
  final bool asksToDelete;

  /// How many languages the question before deleting names; the rest are
  /// counted.
  final int namesAtMost;

  /// How soon a press on the same language is another one. What a press does
  /// changes with it, so that the second of a double tap would pause what the
  /// first one began.
  final Duration repeatAfter;

  /// These rules with the given ones replaced.
  SpeechSettingsPolicy copyWith({
    bool? choosesAbsent,
    bool? pausesDownloads,
    bool? deletesOne,
    bool? asksToDelete,
    int? namesAtMost,
    Duration? repeatAfter,
  }) => SpeechSettingsPolicy(
    choosesAbsent: choosesAbsent ?? this.choosesAbsent,
    pausesDownloads: pausesDownloads ?? this.pausesDownloads,
    deletesOne: deletesOne ?? this.deletesOne,
    asksToDelete: asksToDelete ?? this.asksToDelete,
    namesAtMost: namesAtMost ?? this.namesAtMost,
    repeatAfter: repeatAfter ?? this.repeatAfter,
  );

  @override
  bool operator ==(Object other) =>
      other is SpeechSettingsPolicy &&
      other.choosesAbsent == choosesAbsent &&
      other.pausesDownloads == pausesDownloads &&
      other.deletesOne == deletesOne &&
      other.asksToDelete == asksToDelete &&
      other.namesAtMost == namesAtMost &&
      other.repeatAfter == repeatAfter;

  @override
  int get hashCode => Object.hash(
    choosesAbsent,
    pausesDownloads,
    deletesOne,
    asksToDelete,
    namesAtMost,
    repeatAfter,
  );
}
