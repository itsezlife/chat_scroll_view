/// When what the server was not reached about is asked again.
///
/// **Seam:** [ServerReturnWatch] over a link a test turns.
library;

import 'package:chat_scroll_view_example/src/common/util/server_return_watch.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tells each time the link comes back, not that it is there, nor that '
      'it went, and nothing once let go', () {
    final link = ValueNotifier(true);
    addTearDown(link.dispose);
    var told = 0;
    final watch = ServerReturnWatch(link, () => told++);
    expect(told, 0);

    link.value = false;
    expect(told, 0);
    link.value = true;
    expect(told, 1);
    link
      ..value = false
      ..value = true;
    expect(told, 2);

    watch
      ..dispose()
      ..dispose();
    link
      ..value = false
      ..value = true;
    expect(told, 2);
  });

  test('a link that was down from the start tells as it comes up', () {
    final link = ValueNotifier(false);
    addTearDown(link.dispose);
    var told = 0;
    final watch = ServerReturnWatch(link, () => told++);
    addTearDown(watch.dispose);
    link.value = true;
    expect(told, 1);
  });

  test('with no link there is nothing to tell', () {
    ServerReturnWatch(null, () => fail('told')).dispose();
  });
}
