import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final strings = ChromeStringsPresets.english;

  Future<ValueNotifier<ConnectionStatus>> pumpLine(WidgetTester tester) async {
    final status = ValueNotifier(ConnectionStatus.online);
    addTearDown(status.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ChromeStringsScope(
          strings: strings,
          child: Scaffold(
            body: ConnectionStatusLine(
              status: status,
              child: const Text('last seen recently'),
            ),
          ),
        ),
      ),
    );
    return status;
  }

  testWidgets('online shows the child', (tester) async {
    await pumpLine(tester);
    expect(find.text('last seen recently'), findsOneWidget);
    expect(find.text(strings.connection.connecting), findsNothing);
  });

  // Each status the line shows and its words.
  final table = <ConnectionStatus, String?>{
    ConnectionStatus.waitingForNetwork: strings.connection.waitingForNetwork,
    ConnectionStatus.connecting: strings.connection.connecting,
    ConnectionStatus.updating: strings.connection.updating,
    ConnectionStatus.online: null,
  };
  for (final MapEntry(key: status, value: label) in table.entries) {
    test('${status.name} reads ${label ?? 'nothing'}', () {
      expect(ConnectionStatusLine.labelOf(strings.connection, status), label);
    });
  }

  testWidgets('a status replaces the child, in the chrome text', (
    tester,
  ) async {
    final status = await pumpLine(tester);
    status.value = ConnectionStatus.waitingForNetwork;
    await tester.pumpAndSettle();
    expect(find.text('last seen recently'), findsNothing);
    final label = find.text(strings.connection.waitingForNetwork);
    expect(label, findsOneWidget);
    expectChromeText(tester, within: find.byType(ConnectionStatusLine));
    expect(
      tester.getSemantics(label),
      isSemantics(
        label: strings.connection.waitingForNetwork,
        isLiveRegion: true,
      ),
    );

    status.value = ConnectionStatus.connecting;
    await tester.pumpAndSettle();
    expect(find.text(strings.connection.connecting), findsOneWidget);

    status.value = ConnectionStatus.online;
    await tester.pumpAndSettle();
    expect(find.text('last seen recently'), findsOneWidget);
    expect(find.text(strings.connection.connecting), findsNothing);
  });
}
