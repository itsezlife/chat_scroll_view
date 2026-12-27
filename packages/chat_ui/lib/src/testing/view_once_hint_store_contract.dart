import 'dart:async';

import 'package:chat_ui/src/view_once/view_once_request.dart';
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
        int times() =>
            store.timesOf(kind: ViewOnceKind.voice, isIncoming: true);
        expect(times(), 0);
        store.shown(kind: ViewOnceKind.voice, isIncoming: true);
        expect(times(), 1);
        store.shown(kind: ViewOnceKind.voice, isIncoming: true);
        expect(times(), 2);
      });

      for (final counted in ViewOnceKind.values) {
        test('counts ${counted.name} and each side by itself', () {
          store.shown(kind: counted, isIncoming: true);
          for (final kind in ViewOnceKind.values) {
            for (final isIncoming in [true, false]) {
              expect(
                store.timesOf(kind: kind, isIncoming: isIncoming),
                kind == counted && isIncoming ? 1 : 0,
                reason: '${kind.name}, ${isIncoming ? 'incoming' : 'sent'}',
              );
            }
          }
        });
      }
    });
  }
}
