/// On touch platforms the field claims a horizontal drag only while it has a
/// selection: a drag over a caret goes to a horizontal drag around the field
/// (a page's back swipe), as a platform text field leaves it; a drag over a
/// selection stays the field's.
///
/// **Seam:** a focused field under a horizontal drag detector, driven by a
/// pointer drag; observed through which of the two heard the drag.
library;

import 'package:composer_editable/composer_editable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TextEditingController controller;
  late FocusNode focusNode;

  setUp(() {
    controller = TextEditingController(text: 'alpha beta gamma');
    focusNode = FocusNode();
  });
  tearDown(() {
    controller.dispose();
    focusNode.dispose();
  });

  Future<List<double>> pumpUnderDrag(WidgetTester tester) async {
    final around = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GestureDetector(
            onHorizontalDragUpdate: (details) => around.add(details.delta.dx),
            child: Center(
              child: SizedBox(
                width: 320,
                child: ExtendedTextField(
                  controller: controller,
                  focusNode: focusNode,
                  autofocus: true,
                  maxLines: 4,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return around;
  }

  Future<void> dragOnField(WidgetTester tester) async {
    final from = tester.getCenter(find.byType(ExtendedEditableText));
    final gesture = await tester.startGesture(from);
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(12, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets(
    'a drag over a caret is the one around the field',
    (tester) async {
      final around = await pumpUnderDrag(tester);
      controller.selection = const TextSelection.collapsed(offset: 3);
      await tester.pump();
      await dragOnField(tester);
      expect(around, isNotEmpty);
      expect(controller.selection, const TextSelection.collapsed(offset: 3));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'a drag over a selection stays the field\'s',
    (tester) async {
      final around = await pumpUnderDrag(tester);
      controller.selection = const TextSelection(
        baseOffset: 6,
        extentOffset: 10,
      );
      await tester.pump();
      await dragOnField(tester);
      expect(around, isEmpty);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
