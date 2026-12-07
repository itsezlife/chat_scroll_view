import 'package:meta/meta.dart';

/// Why the sync engine asks the server what changed.
enum SyncTrigger {
  /// The app started, from the stored state (or none).
  launch,

  /// The app came back to the foreground after the engine paused.
  foreground,

  /// The live feed came back after a drop: anything in between may be lost.
  reconnect,

  /// A push said the account moved.
  push,

  /// A batch past a gap waited the gap wait and the missing ones never came.
  gap,

  /// A chat was opened whose own catch-up is still owed.
  chatOpened,

  /// The account log could not list the changes (or a chat's), so chats
  /// catch up on their own.
  tooLong,
}

/// Where the sync engine is, one of a closed set.
///
/// | Phase | Meaning |
/// | --- | --- |
/// | [idle] | In step with every batch received |
/// | [holding] | A batch past a gap is held; the gap wait runs |
/// | [catchingUp] | Asking the server what changed (the header reads Updating) |
/// | [paused] | In the background on a platform whose live feed may die there; the return asks what changed |
/// | [failed] | The server refused, answered badly, or the store failed; a retry is due |
@immutable
sealed class SyncPhase {
  /// A batch past a gap is held: the device waits for the batches after
  /// cursor [gapAfter].
  const factory SyncPhase.holding({required int gapAfter}) = SyncPhase$Holding;

  /// The engine asks the server what changed, because of [trigger].
  const factory SyncPhase.catchingUp(SyncTrigger trigger) =
      SyncPhase$CatchingUp;

  /// The last catch-up or write failed with [error]; the cursor did not
  /// move, and a retry is due.
  const factory SyncPhase.failed(Object error) = SyncPhase$Failed;

  const SyncPhase._();

  /// In step: nothing held, nothing asked.
  static const SyncPhase idle = SyncPhase$Idle._();

  /// In the background, where the live feed may die: the return to the
  /// foreground asks what changed.
  static const SyncPhase paused = SyncPhase$Paused._();
}

/// [SyncPhase.idle].
final class SyncPhase$Idle extends SyncPhase {
  const SyncPhase$Idle._() : super._();

  @override
  String toString() => 'SyncPhase.idle';
}

/// [SyncPhase.holding].
final class SyncPhase$Holding extends SyncPhase {
  /// See [SyncPhase.holding].
  const SyncPhase$Holding({required this.gapAfter}) : super._();

  /// The device's cursor: the batches right after it are missing.
  final int gapAfter;

  @override
  bool operator ==(Object other) =>
      other is SyncPhase$Holding && other.gapAfter == gapAfter;

  @override
  int get hashCode => gapAfter.hashCode;

  @override
  String toString() => 'SyncPhase.holding(after $gapAfter)';
}

/// [SyncPhase.catchingUp].
final class SyncPhase$CatchingUp extends SyncPhase {
  /// See [SyncPhase.catchingUp].
  const SyncPhase$CatchingUp(this.trigger) : super._();

  /// Why.
  final SyncTrigger trigger;

  @override
  bool operator ==(Object other) =>
      other is SyncPhase$CatchingUp && other.trigger == trigger;

  @override
  int get hashCode => trigger.hashCode;

  @override
  String toString() => 'SyncPhase.catchingUp(${trigger.name})';
}

/// [SyncPhase.paused].
final class SyncPhase$Paused extends SyncPhase {
  const SyncPhase$Paused._() : super._();

  @override
  String toString() => 'SyncPhase.paused';
}

/// [SyncPhase.failed].
final class SyncPhase$Failed extends SyncPhase {
  /// See [SyncPhase.failed].
  const SyncPhase$Failed(this.error) : super._();

  /// What failed.
  final Object error;

  @override
  bool operator ==(Object other) =>
      other is SyncPhase$Failed && other.error == error;

  @override
  int get hashCode => error.hashCode;

  @override
  String toString() => 'SyncPhase.failed($error)';
}
