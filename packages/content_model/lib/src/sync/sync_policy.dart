import 'package:meta/meta.dart';

/// The sync engine's timings and limits, per platform.
///
/// | | [mobile] | [desktop] | [web] |
/// | --- | --- | --- | --- |
/// | [gapWait] | 1 s | 1 s | 1 s |
/// | [launchLimitOnWifi] / [launchLimit] | 5000 / 1000 | 5000 / 1000 | 5000 / 1000 |
/// | [chatPageSize] | 100 | 100 | 100 |
/// | [pauseAfter] | 5 s | never | never |
/// | [retryAfter] … [retryCap] | 1 s … 64 s | same | same |
///
/// The presets differ only in the background: a phone's live feed may die
/// there, so the engine pauses and asks what changed on the way back; a
/// desktop or a browser tab keeps its feed and relies on the reconnect and
/// the gap wait. The host picks the preset of its platform or builds its own.
@immutable
final class SyncPolicy {
  /// A policy with these values; see the class table for the presets'.
  const SyncPolicy({
    this.gapWait = const Duration(seconds: 1),
    this.launchLimitOnWifi = 5000,
    this.launchLimit = 1000,
    this.chatPageSize = 100,
    this.pauseAfter,
    this.retryAfter = const Duration(seconds: 1),
    this.retryCap = const Duration(seconds: 64),
  });

  /// Android and iOS.
  static const SyncPolicy mobile = SyncPolicy(pauseAfter: Duration(seconds: 5));

  /// A desktop window.
  static const SyncPolicy desktop = SyncPolicy();

  /// A browser tab, wide or narrow.
  static const SyncPolicy web = SyncPolicy();

  /// How long a batch past a gap waits for the missing ones before the
  /// engine asks for the difference. One value everywhere: the live feed
  /// delivers in commit order, so a gap is rare and real.
  final Duration gapWait;

  /// The count cutoff of the first difference after a launch on Wi-Fi:
  /// past that many updates, the server answers too long and the chat list
  /// is reloaded instead.
  final int launchLimitOnWifi;

  /// The count cutoff of the first difference after a launch on any other
  /// network.
  final int launchLimit;

  /// How many chats one page of the chat list asks for.
  final int chatPageSize;

  /// How long in the background before the engine pauses, or null when it
  /// never does. Shorter absences than this rarely lose the feed, and when
  /// they do the feed's resubscribe is a reconnect, so a quick app switch
  /// costs no request.
  final Duration? pauseAfter;

  /// The wait before the first retry after a failure; each further failure
  /// doubles it, up to [retryCap].
  final Duration retryAfter;

  /// The longest wait between retries.
  final Duration retryCap;

  @override
  bool operator ==(Object other) =>
      other is SyncPolicy &&
      other.gapWait == gapWait &&
      other.launchLimitOnWifi == launchLimitOnWifi &&
      other.launchLimit == launchLimit &&
      other.chatPageSize == chatPageSize &&
      other.pauseAfter == pauseAfter &&
      other.retryAfter == retryAfter &&
      other.retryCap == retryCap;

  @override
  int get hashCode => Object.hash(
    gapWait,
    launchLimitOnWifi,
    launchLimit,
    chatPageSize,
    pauseAfter,
    retryAfter,
    retryCap,
  );
}
