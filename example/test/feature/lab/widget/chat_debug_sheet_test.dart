import 'package:chat_scroll_view_example/src/feature/chat/model/debug_tools.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_debug_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> open(WidgetTester tester) async {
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
                onPressed: () => ChatDebugSheet.show(
                  context,
                  tools: [
                    for (var i = 0; i < 4; i++)
                      DebugTool(
                        id: 'tool$i',
                        icon: Icons.build,
                        title: 'Tool $i',
                        description: 'Does $i',
                        open: (_) async {},
                      ),
                  ],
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

  testWidgets('a pull down on the tools closes the sheet', (tester) async {
    await open(tester);
    await tester.drag(find.text('Tool 1'), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byType(ChatDebugSheet), findsNothing);
  });

  testWidgets('a pull down on the title closes the sheet', (tester) async {
    await open(tester);
    await tester.drag(find.text(ChatDebugSheet.title), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byType(ChatDebugSheet), findsNothing);
  });

  testWidgets('a short pull springs back', (tester) async {
    await open(tester);
    final rest = tester.getTopLeft(find.text('Tool 0'));
    await tester.timedDrag(
      find.text('Tool 1'),
      const Offset(0, 40),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChatDebugSheet), findsOneWidget);
    expect(tester.getTopLeft(find.text('Tool 0')), rest);
  });
}
