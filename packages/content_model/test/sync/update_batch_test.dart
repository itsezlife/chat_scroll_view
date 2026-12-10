import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  final date = DateTime.utc(2026, 12, 7);

  UpdateBatch batch({required int pts, required int count}) => UpdateBatch(
    [for (var i = 0; i < count; i++) const SyncUpdate.unknown('kind')],
    pts: pts,
    ptsCount: count,
    date: date,
  );

  group('UpdateBatch.placeAfter (the apply rule)', () {
    // Rows: the device's cursor, the batch, where it goes.
    final table =
        <({String rule, int local, int pts, int count, BatchPlace place})>[
          (
            rule: 'starts at the cursor: fits',
            local: 10,
            pts: 11,
            count: 1,
            place: BatchPlace.fits,
          ),
          (
            rule: 'several updates starting at the cursor: fits',
            local: 10,
            pts: 13,
            count: 3,
            place: BatchPlace.fits,
          ),
          (
            rule: 'moves nothing at the cursor: fits',
            local: 10,
            pts: 10,
            count: 0,
            place: BatchPlace.fits,
          ),
          (
            rule: 'ends at the cursor: duplicate',
            local: 10,
            pts: 10,
            count: 1,
            place: BatchPlace.duplicate,
          ),
          (
            rule: 'ends before the cursor: duplicate',
            local: 10,
            pts: 7,
            count: 2,
            place: BatchPlace.duplicate,
          ),
          (
            rule: 'moves nothing before the cursor: duplicate',
            local: 10,
            pts: 9,
            count: 0,
            place: BatchPlace.duplicate,
          ),
          (
            rule: 'starts past the cursor: gap',
            local: 10,
            pts: 13,
            count: 1,
            place: BatchPlace.gap,
          ),
          (
            rule: 'moves nothing past the cursor: gap',
            local: 10,
            pts: 12,
            count: 0,
            place: BatchPlace.gap,
          ),
          (
            rule: 'overlaps the cursor: gap (the difference answers it)',
            local: 10,
            pts: 12,
            count: 4,
            place: BatchPlace.gap,
          ),
          (
            rule: 'the first batch of a new log: fits',
            local: 0,
            pts: 1,
            count: 1,
            place: BatchPlace.fits,
          ),
        ];

    for (final row in table) {
      test(row.rule, () {
        expect(
          batch(pts: row.pts, count: row.count).placeAfter(row.local),
          row.place,
        );
      });
    }
  });

  group('UpdateBatch', () {
    test('its state is the cursor and date after it', () {
      expect(batch(pts: 5, count: 2).state, SyncState(pts: 5, date: date));
    });

    test('rejects a count below zero or past its cursor', () {
      expect(() => batch(pts: 5, count: -1), throwsArgumentError);
      expect(
        () => UpdateBatch(const [], pts: 1, ptsCount: 2, date: date),
        throwsArgumentError,
      );
    });

    test('is a value, its updates copied', () {
      final updates = [const SyncUpdate.unknown('a')];
      final a = UpdateBatch(updates, pts: 1, ptsCount: 1, date: date);
      updates.add(const SyncUpdate.unknown('b'));

      expect(a.updates, [const SyncUpdate.unknown('a')]);
      expect(
        a,
        UpdateBatch(updates.take(1).toList(), pts: 1, ptsCount: 1, date: date),
      );
      expect(
        () => a.updates.add(const SyncUpdate.unknown('c')),
        throwsUnsupportedError,
      );
    });
  });

  group('SyncState', () {
    test('is a value, dates compared as instants', () {
      expect(
        SyncState(pts: 3, date: date),
        SyncState(pts: 3, date: date.toLocal()),
      );
      expect(
        SyncState(pts: 3, date: date).hashCode,
        SyncState(pts: 3, date: date.toLocal()).hashCode,
      );
      expect(
        SyncState(pts: 3, date: date),
        isNot(SyncState(pts: 4, date: date)),
      );
    });

    test('rejects a cursor below zero', () {
      expect(() => SyncState(pts: -1, date: date), throwsArgumentError);
    });
  });
}
