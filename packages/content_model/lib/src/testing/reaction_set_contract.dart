import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What a [ReactionSetContract] run needs to know about a [ReactionSet].
final class ReactionSetHarness {
  /// A harness over [set]. [outside] is an emoji the set does not have,
  /// [custom] any custom reaction. [close], when given, releases the set
  /// after the test.
  const ReactionSetHarness({
    required this.set,
    required this.outside,
    required this.custom,
    this.close,
  });

  /// The set under test; not empty.
  final ReactionSet set;

  /// An emoji that is no reaction of the set.
  final Reaction outside;

  /// A custom reaction.
  final Reaction custom;

  /// Releases the set after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [ReactionSet] must have, as a test suite to run
/// against an implementation.
abstract final class ReactionSetContract {
  /// Runs the [ReactionSet] contract against the harnesses [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<ReactionSetHarness> Function() create) {
    group('ReactionSet contract', () {
      late ReactionSetHarness harness;
      ReactionSet set() => harness.set;

      setUp(() async => harness = await create());
      tearDown(() async => harness.close?.call());

      test('the order names each emoji once, and no custom reaction', () {
        final order = set().order;

        expect(order, isNotEmpty);
        expect(order.toSet(), hasLength(order.length));
        expect(order, everyElement(isA<Reaction$Emoji>()));
      });

      test('contains the reactions of its order and no other', () {
        expect(set().order.every(set().contains), isTrue);
        expect(set().contains(harness.outside), isFalse);
        expect(set().contains(harness.custom), isFalse);
      });

      test('a custom reaction is its own content, but for the effect', () {
        for (final role in ReactionRole.values) {
          expect(
            set().contentOf(harness.custom, role),
            role == ReactionRole.around ? isNull : harness.custom.key,
            reason: role.name,
          );
        }
      });

      test('an emoji outside the set has no content', () {
        for (final role in ReactionRole.values) {
          expect(
            set().contentOf(harness.outside, role),
            isNull,
            reason: role.name,
          );
        }
      });

      test('the content of a role stays the same', () {
        for (final reaction in set().order) {
          for (final role in ReactionRole.values) {
            expect(
              set().contentOf(reaction, role),
              set().contentOf(reaction, role),
            );
          }
        }
      });
    });
  }
}
