import 'dart:async';

import 'package:chat_ui/src/header/header_tap_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only an action that leaves shuts it for good', () async {
    final guard = HeaderTapGuard()..run(() async => true);
    expect(guard.isBusy, isTrue);
    await pumpEventQueue();
    expect(guard.isBusy, isFalse);
    guard.run(() async => true, leaves: true);
    await pumpEventQueue();
    expect(guard.isBusy, isTrue);
  });

  test('an action that fails, at once or later, frees it', () async {
    for (final action in <Future<void> Function()>[
      () => throw StateError('at once'),
      () async => throw StateError('later'),
    ]) {
      final errors = <Object>[];
      final guard = HeaderTapGuard();
      runZonedGuarded(() => guard.run(action), (error, _) => errors.add(error));
      await pumpEventQueue();
      expect(guard.isBusy, isFalse);
      expect(errors, [isA<StateError>()]);
    }
  });
}
