import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What a [QuietModesContract] run needs: the seam, and the system behind it.
final class QuietModesHarness {
  /// A harness over [modes], whose system starts with no quiet mode;
  /// [report] makes the system say that exactly these hold, and [close]
  /// releases the seam after the test.
  const QuietModesHarness({
    required this.modes,
    required this.report,
    this.close,
  });

  /// The seam under test.
  final QuietModes modes;

  /// Makes the system report a set of modes; completes when the seam has
  /// heard of it.
  final FutureOr<void> Function(Set<QuietMode> modes) report;

  /// Releases the seam after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [QuietModes] must have, as a test suite to run against
/// an implementation.
abstract final class QuietModesContract {
  /// Runs the [QuietModes] contract against the harnesses [create] returns;
  /// [create] is called once per test. [supported] are the modes the platform
  /// can tell.
  static void run(
    FutureOr<QuietModesHarness> Function() create, {
    Set<QuietMode> supported = const {...QuietMode.values},
  }) {
    group('QuietModes contract', () {
      late QuietModesHarness h;
      late List<Set<QuietMode>> told;

      setUp(() async {
        h = await create();
        told = [];
        final active = h.modes.active;
        void listen() => told.add(active.value);
        active.addListener(listen);
        addTearDown(() => active.removeListener(listen));
      });
      tearDown(() async => h.close?.call());

      test('starts with none', () {
        expect(h.modes.active.value, isEmpty);
      });

      for (final mode in supported) {
        test('tells ${mode.name}, and that it is over', () async {
          await h.report({mode});
          expect(h.modes.active.value, {mode});

          await h.report(const {});
          expect(h.modes.active.value, isEmpty);
          expect(told, [
            {mode},
            <QuietMode>{},
          ]);
        });
      }

      test('says nothing when the same is reported again', () async {
        final mode = supported.first;
        await h.report({mode});
        await h.report({mode});

        expect(told, hasLength(1));
      });

      test('a set it gave does not change under the reader', () async {
        final reported = {supported.first};
        await h.report(reported);
        final given = h.modes.active.value;
        reported.clear();
        await h.report(const {});

        expect(given, {supported.first});
      });
    });
  }
}
