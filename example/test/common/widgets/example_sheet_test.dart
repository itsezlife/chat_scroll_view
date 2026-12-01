import 'package:chat_scroll_view_example/src/common/widgets/example_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> open(WidgetTester tester, {required int rows}) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => ExampleSheet.show<void>(
                  context,
                  builder: (context) => Column(
                    children: [
                      for (var i = 0; i < rows; i++)
                        SizedBox(height: 48, child: Text('row $i')),
                    ],
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('a pull down on short content closes the sheet', (tester) async {
    await open(tester, rows: 3);
    await tester.drag(find.text('row 1'), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byType(ExampleSheet), findsNothing);
  });

  testWidgets('a short pull springs back and the sheet stays', (tester) async {
    await open(tester, rows: 3);
    final rest = tester.getTopLeft(find.text('row 0'));
    await tester.timedDrag(
      find.text('row 1'),
      const Offset(0, 40),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ExampleSheet), findsOneWidget);
    expect(tester.getTopLeft(find.text('row 0')), rest);
  });

  testWidgets(
    'tall content scrolled down scrolls back first; a pull past its top '
    'then closes the sheet',
    (tester) async {
      await open(tester, rows: 40);
      double top() => tester.getTopLeft(find.text('row 0')).dy;
      final rest = top();
      await tester.drag(find.text('row 5'), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(top(), lessThan(rest - 200));

      await tester.timedDrag(
        find.text('row 10'),
        const Offset(0, 150),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      // The content scrolled back; the sheet did not move.
      expect(find.byType(ExampleSheet), findsOneWidget);
      expect(top(), lessThan(rest));

      // One quick drag: the content scrolls to its top and the rest pulls.
      await tester.drag(find.text('row 8'), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.byType(ExampleSheet), findsNothing);
    },
  );
}
