import 'dart:async';

import 'package:chat_ui/src/view_once/view_once_seams.dart';
import 'package:flutter_test/flutter_test.dart';

/// The behaviour every [ViewOnceHintStore] must have, as a test suite to run
/// against an implementation.
abstract final class ViewOnceHintStoreContract {
  /// Runs the [ViewOnceHintStore] contract against the empty store [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<ViewOnceHintStore> Function() create) {
    group('ViewOnceHintStore contract', () {
      late ViewOnceHintStore store;
      setUp(() async => store = await create());

      test('counts each time, at once', () {
        expect(store.timesOf(isRound: false, isIncoming: true), 0);
        store.shown(isRound: false, isIncoming: true);
        expect(store.timesOf(isRound: false, isIncoming: true), 1);
        store.shown(isRound: false, isIncoming: true);
        expect(store.timesOf(isRound: false, isIncoming: true), 2);
      });

      test('counts each kind and each side by itself', () {
        store.shown(isRound: true, isIncoming: true);
        expect(
          [
            for (final isRound in [true, false])
              for (final isIncoming in [true, false])
                store.timesOf(isRound: isRound, isIncoming: isIncoming),
          ],
          [1, 0, 0, 0],
        );
      });
    });
  }
}
