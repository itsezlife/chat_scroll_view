/// The clear of the message cache: its phases, a failure and a burst.
///
/// **Seam:** `CacheClearController` over the clear it is given.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/settings/controller/cache_clear_controller.dart';
import 'package:chat_scroll_view_example/src/feature/settings/controller/cache_clear_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<Completer<void>> clears;
  late CacheClearController controller;

  setUp(() {
    clears = [];
    controller = CacheClearController(
      clear: () {
        final clear = Completer<void>();
        clears.add(clear);
        return clear.future;
      },
    );
    addTearDown(controller.dispose);
  });

  test('a clear runs, then is done; a later one clears again', () async {
    expect(controller.state, isA<CacheClearState$Idle>());
    final done = controller.clear();
    await pumpEventQueue();
    expect(controller.state, isA<CacheClearState$Processing>());
    clears.single.complete();
    await done;
    expect(controller.state, isA<CacheClearState$Succeeded>());

    unawaited(controller.clear());
    await pumpEventQueue();
    expect(clears, hasLength(2));
  });

  test('a clear that throws fails with the error, and can run again', () async {
    final error = StateError('locked');
    final done = controller.clear();
    await pumpEventQueue();
    clears.single.completeError(error);
    await done;
    expect(
      controller.state,
      isA<CacheClearState$Failed>().having((s) => s.error, 'error', error),
    );

    unawaited(controller.clear());
    await pumpEventQueue();
    expect(controller.state, isA<CacheClearState$Processing>());
  });

  test('a burst clears once', () async {
    unawaited(controller.clear());
    unawaited(controller.clear());
    await pumpEventQueue();
    unawaited(controller.clear());
    await pumpEventQueue();
    expect(clears, hasLength(1));
  });
}
