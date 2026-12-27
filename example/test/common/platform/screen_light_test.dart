/// The screen as bright as it gets, by the platform's side.
///
/// **Seam:** `ScreenLight` over its channel.
library;

import 'package:chat_scroll_view_example/src/common/platform/screen_light.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('test/light');

  testWidgets('it is asked bright and back', (tester) async {
    final calls = <(String, Object?)>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add((call.method, call.arguments));
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    const ScreenLight(channel: channel)
      ..set(true)
      ..set(false);
    await tester.pump();
    expect(calls, [('bright', true), ('bright', false)]);
  });

  testWidgets('a platform without it is left alone', (tester) async {
    const ScreenLight(channel: channel).set(true);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
