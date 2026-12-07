import 'package:content_model/src/sync/sync_state.dart';
import 'package:content_model/src/sync/sync_update.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// Where an [UpdateBatch] goes against the device's cursor
/// ([UpdateBatch.placeAfter]).
enum BatchPlace {
  /// It starts at the cursor: apply it and move the cursor to its end.
  fits,

  /// It ends at or before the cursor: already applied, drop it.
  duplicate,

  /// Something before it is missing: hold it until the missing batches
  /// arrive, or ask for the difference.
  gap,
}

/// What one live event or one row of the update log carries: [updates], in
/// order, which move the cursor by [ptsCount] to [pts], at the server's
/// [date].
@immutable
final class UpdateBatch {
  /// The [updates] that move the cursor by [ptsCount] to [pts]. The list is
  /// copied and then unmodifiable.
  UpdateBatch(
    List<SyncUpdate> updates, {
    required this.pts,
    required this.ptsCount,
    required this.date,
  }) : updates = List.unmodifiable(updates) {
    if (ptsCount < 0) {
      throw ArgumentError.value(ptsCount, 'ptsCount', 'is below zero');
    }
    if (ptsCount > pts) {
      throw ArgumentError.value(ptsCount, 'ptsCount', 'moves past cursor 0');
    }
  }

  /// The changes, oldest first.
  final List<SyncUpdate> updates;

  /// The cursor after the batch.
  final int pts;

  /// How far the batch moves the cursor. Usually the number of updates; a
  /// server may count differently (an update that moves nothing).
  final int ptsCount;

  /// The server's time of the batch.
  final DateTime date;

  /// The device's state once the batch is applied.
  SyncState get state => SyncState(pts: pts, date: date);

  /// Where the batch goes when the device's cursor is [local].
  ///
  /// It fits when it starts exactly at [local]. Otherwise it is a duplicate
  /// when it ends at or before [local], and past a gap when it ends after
  /// it. A batch that overlaps [local] (starts before it, ends after it) is
  /// a gap too, not a partial apply: the device cannot tell which of its
  /// updates it already has, and the difference answers that exactly.
  BatchPlace placeAfter(int local) {
    if (pts - ptsCount == local) return BatchPlace.fits;
    if (pts <= local) return BatchPlace.duplicate;
    return BatchPlace.gap;
  }

  @override
  bool operator ==(Object other) =>
      other is UpdateBatch &&
      other.pts == pts &&
      other.ptsCount == ptsCount &&
      other.date.microsecondsSinceEpoch == date.microsecondsSinceEpoch &&
      ValueEquality.lists(other.updates, updates);

  @override
  int get hashCode => Object.hash(
    pts,
    ptsCount,
    date.microsecondsSinceEpoch,
    Object.hashAll(updates),
  );

  @override
  String toString() =>
      'UpdateBatch(${pts - ptsCount}..$pts, ${updates.length} updates)';
}
