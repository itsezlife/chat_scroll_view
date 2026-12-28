/// What the field feels like goes through the chrome's door.
///
/// **Seam:** `ChromeCues`, through a mounted `ComposerView`.
library;

import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:composer_editable/composer_editable.dart'
    show ExtendedEditableText;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/composer_harness.dart';

void main() {
  late ComposerController controller;

  setUp(() => controller = ComposerController());
  tearDown(() => controller.dispose());

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      composerHarness(
        ComposerView(
          controller: controller,
          spec: ComposerSpec(actions: const []),
        ),
      ),
    );
    await enterFieldText(tester, 'hello world');
    await tester.pumpAndSettle();
  }

  testWidgets('a long press on a word is the moment textHeld, and assistive '
      'technology is told of it as before', (tester) async {
    final sink = RecordingChromeCueSink();
    ChromeCues.bind(ChromeCues(sink: sink));
    addTearDown(ChromeCues.unbind);
    final semantics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        semantics.add(message);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            SystemChannels.accessibility,
            null,
          ),
    );
    await show(tester);
    await tester.longPress(find.byType(ExtendedEditableText));
    expect(sink.moments, [ChromeMoment.textHeld]);
    expect(
      semantics.whereType<Map<Object?, Object?>>().map((m) => m['type']),
      contains(const LongPressSemanticsEvent().type),
    );
    await tester.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
