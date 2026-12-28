import 'package:chrome_foundation/src/cue/chrome_cue.dart';
import 'package:chrome_foundation/src/cue/chrome_cue_sink.dart';
import 'package:chrome_foundation/src/cue/chrome_cue_table.dart';
import 'package:chrome_foundation/src/cue/chrome_moment.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the cue door asks of every [ChromeCueSink]: it takes any cue, at any
/// time, and never throws.
abstract final class ChromeCueSinkContract {
  /// Runs the contract on the sinks [create] makes.
  static void run(String name, ValueGetter<ChromeCueSink> create) {
    group('ChromeCueSink contract: $name', () {
      setUp(TestWidgetsFlutterBinding.ensureInitialized);

      test('takes every row of every preset', () {
        final sink = create();
        for (final table in [
          for (final platform in TargetPlatform.values)
            for (final web in [false, true])
              ChromeCueTable.forPlatform(platform, web: web),
        ]) {
          for (final moment in table.moments) {
            if (table[moment] case final cue when !cue.isNone) {
              expect(() => sink.play(moment, cue), returnsNormally);
            }
          }
        }
      });

      test('takes every haptic kind, alone and with a sound', () {
        final sink = create();
        for (final haptic in ChromeHapticKind.values) {
          for (final sound in [null, ChromeSoundSlot.sent]) {
            expect(
              () => sink.play(
                ChromeMoment.messageSent,
                ChromeCue(haptic: haptic, sound: sound),
              ),
              returnsNormally,
            );
          }
        }
      });

      test('takes a slot and a moment it has never heard of', () {
        expect(
          () => create().play(
            const ChromeMoment('unknown moment'),
            const ChromeCue(sound: ChromeSoundSlot('unknown slot'), volume: 0),
          ),
          returnsNormally,
        );
      });

      test('takes a burst', () {
        final sink = create();
        for (var i = 0; i < 100; i++) {
          sink.play(
            ChromeMoment.messageSent,
            const ChromeCue(
              haptic: ChromeHapticKind.light,
              sound: ChromeSoundSlot.sent,
            ),
          );
        }
      });
    });
  }
}
