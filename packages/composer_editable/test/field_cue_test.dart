/// The field's cue hook: its default makes stock's calls, and a player put
/// in place hears the cues instead.
///
/// **Seam:** `ExtendedFieldCues.play`.
library;

import 'package:composer_editable/composer_editable.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'gesture_harness.dart';

void main() {
  late List<Object?> platform;

  void listen(WidgetTester tester) {
    platform = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          platform.add(call.arguments ?? 'vibrate');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  testWidgets(
    'by default a long press is felt as stock has it',
    (tester) async {
      listen(tester);
      final field = GestureFieldHarness();
      addTearDown(field.dispose);
      await field.pump(tester);
      await field.longPressAtOffset(8);
      expect(platform, ['vibrate']);
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('by default a moved handle clicks', (tester) async {
    listen(tester);
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          ExtendedFieldCues.play(context, ExtendedFieldCue.handleMoved);
          return const SizedBox();
        },
      ),
    );
    expect(platform, ['HapticFeedbackType.selectionClick']);
  });

  testWidgets(
    'a player in place hears the field, and the platform nothing',
    (tester) async {
      listen(tester);
      final cues = <ExtendedFieldCue>[];
      ExtendedFieldCues.play = (context, cue) => cues.add(cue);
      addTearDown(() => ExtendedFieldCues.play = ExtendedFieldCues.system);
      final field = GestureFieldHarness();
      addTearDown(field.dispose);
      await field.pump(tester);
      await field.longPressAtOffset(8);
      expect(cues, [ExtendedFieldCue.held]);
      expect(platform, isEmpty);
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
