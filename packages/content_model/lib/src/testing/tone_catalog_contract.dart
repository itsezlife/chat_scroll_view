import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What a [ToneCatalogContract] run needs: the seam and the host behind it.
final class ToneCatalogHarness {
  /// A harness over [catalog], not loaded, whose host has [ready] and
  /// [pending], neither of the account.
  const ToneCatalogHarness({
    required this.catalog,
    required this.ready,
    required this.pending,
    required this.accepted,
    required this.refused,
    required this.bring,
    required this.setFailing,
    this.close,
  });

  /// The seam under test.
  final ToneCatalog catalog;

  /// A tone whose file is on the device.
  final NoticeToneId ready;

  /// A tone whose file is not.
  final NoticeToneId pending;

  /// A file the catalogue's rules take.
  final ToneCandidate accepted;

  /// A file they do not take, and why.
  final (ToneCandidate, ToneRefusal) refused;

  /// Lets the download of a tone's file end.
  final FutureOr<void> Function(NoticeToneId id) bring;

  /// Makes the host unreachable, or reachable again.
  final void Function({required bool failing}) setFailing;

  /// Releases the seam after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [ToneCatalog] must have, as a test suite to run
/// against an implementation.
abstract final class ToneCatalogContract {
  /// Runs the [ToneCatalog] contract against the harnesses [create] returns;
  /// [create] is called once per test.
  static void run(FutureOr<ToneCatalogHarness> Function() create) {
    group('ToneCatalog contract', () {
      late ToneCatalogHarness h;
      late ToneCatalog catalog;

      setUp(() async {
        h = await create();
        catalog = h.catalog;
      });
      tearDown(() async => h.close?.call());

      List<NoticeToneId> ids() => [
        for (final tone in catalog.tones.value) tone.id,
      ];

      test('knows no tone before it is loaded, and then the host\'s', () async {
        expect(ids(), isEmpty);

        await catalog.load();
        expect(ids(), containsAll([h.ready, h.pending]));
      });

      test('loading the same list again tells nobody', () async {
        await catalog.load();
        var told = 0;
        void listen() => told++;
        catalog.tones.addListener(listen);
        addTearDown(() => catalog.tones.removeListener(listen));

        await catalog.load();
        expect(told, 0);
      });

      test('resolves a tone to its file, one on its way to pending, an '
          'unknown one to missing', () async {
        await catalog.load();

        expect(await catalog.resolve(h.ready), isA<ToneFile$Ready>());
        expect(await catalog.resolve(h.pending), const ToneFile.pending());
        expect(
          await catalog.resolve(const NoticeToneId('no such tone')),
          const ToneFile.missing(),
        );
      });

      test('a pending tone is ready once its file came', () async {
        await catalog.load();
        await catalog.resolve(h.pending);
        await h.bring(h.pending);

        expect(await catalog.resolve(h.pending), isA<ToneFile$Ready>());
      });

      test('an added tone is listed as the account\'s when the call '
          'completes, and plays', () async {
        await catalog.load();
        final before = catalog.tones.value;
        final addition = await catalog.add(h.accepted);

        final tone = (addition as ToneAddition$Added).tone;
        expect(tone.origin, NoticeToneOrigin.account);
        expect(catalog.tones.value, contains(tone));
        expect(before, isNot(contains(tone)));
        expect(await catalog.resolve(tone.id), isA<ToneFile$Ready>());
      });

      test('a file its rules do not take is refused by the same reason, and '
          'adds nothing', () async {
        await catalog.load();
        final before = catalog.tones.value;
        final (candidate, reason) = h.refused;
        expect(catalog.rules.check(candidate, saved: 0), reason);

        expect(await catalog.add(candidate), ToneAddition.refused(reason));
        expect(catalog.tones.value, before);
      });

      test('a removed tone is gone, and twice is once', () async {
        await catalog.load();
        final addition = await catalog.add(h.accepted);
        final id = (addition as ToneAddition$Added).tone.id;

        await catalog.remove(id);
        await catalog.remove(id);
        expect(ids(), isNot(contains(id)));
        expect(await catalog.resolve(id), const ToneFile.missing());
      });

      test('a tone that is not the account\'s cannot be removed', () async {
        await catalog.load();
        await catalog.remove(h.ready);

        expect(ids(), contains(h.ready));
      });

      test('an unreachable host throws and changes nothing', () async {
        await catalog.load();
        final before = catalog.tones.value;
        h.setFailing(failing: true);

        await expectLater(catalog.load(), throwsA(anything));
        await expectLater(catalog.add(h.accepted), throwsA(anything));
        expect(catalog.tones.value, before);

        h.setFailing(failing: false);
        expect(await catalog.add(h.accepted), isA<ToneAddition$Added>());
      });
    });
  }
}
