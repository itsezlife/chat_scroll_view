import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_time.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _meta({required bool edited, required double editedOpacity}) =>
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: MessageMeta(
            createdAt: DateTime.utc(2024, 1, 1, 12),
            color: Colors.white70,
            delivery: null,
            edited: edited,
            editedOpacity: editedOpacity,
          ),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('MessageMeta shows edited when opacity > 0', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_meta(edited: true, editedOpacity: 1));
    final time = MessageTime.clock(DateTime.utc(2024, 1, 1, 12));
    expect(find.bySemanticsLabel('edited $time'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('MessageMeta reserves edited width at opacity 0', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_meta(edited: true, editedOpacity: 1));
    final shown = tester.getSize(find.byType(MessageMeta));

    await tester.pumpWidget(_meta(edited: true, editedOpacity: 0));
    // Width stays reserved while the label fades; unseen, it is not read.
    expect(tester.getSize(find.byType(MessageMeta)), shown);
    final time = MessageTime.clock(DateTime.utc(2024, 1, 1, 12));
    expect(find.bySemanticsLabel(time), findsOneWidget);

    await tester.pumpWidget(_meta(edited: false, editedOpacity: 0));
    expect(
      tester.getSize(find.byType(MessageMeta)).width,
      lessThan(shown.width),
    );
    semantics.dispose();
  });
}
