/// The header panel stack over a chat: its height is the list's top inset,
/// and the messages keep their place while its rows come and go (rule 7).
///
/// **Seam:** `HeaderPanelController.height` into `ChatScrollView.topPadding`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../open/chat_source_support.dart';

HeaderPanelRow _row(HeaderPanelKind kind, double extent) => HeaderPanelRow(
  id: kind.name,
  kind: kind,
  extent: extent,
  builder: (_) => const SizedBox.expand(),
);

void main() {
  final pinned = _row(HeaderPanelKind.pinned, 48);
  final playing = _row(HeaderPanelKind.playing, 36);
  final call = _row(HeaderPanelKind.call, 40);

  for (final (name, policy) in [
    ('Android', HeaderPanelPolicy.androidChat),
    ('iOS', HeaderPanelPolicy.iOSChat),
    ('desktop', HeaderPanelPolicy.desktop),
    ('web', HeaderPanelPolicy.webApp),
  ]) {
    for (final (where, at) in [('at the tail', 99), ('in the middle', 50)]) {
      testWidgets('rule 7, $name, $where: every message keeps its place '
          'while a row comes, is replaced and goes', (tester) async {
        final source = TestChatSource(100);
        final chat = ChatScrollController()..jumpTo(at);
        final stack = HeaderPanelController(
          vsync: tester,
          policy: policy,
          rows: [pinned],
        );
        addTearDown(() {
          chat.dispose();
          source.dispose();
          stack.dispose();
        });
        await tester.pumpWidget(
          MaterialApp(
            home: ChromeThemeScope(
              palette: const ChromePalette.light(),
              child: Stack(
                children: [
                  ChatScrollView(
                    dataSource: source,
                    controller: chat,
                    topPadding: stack.height,
                    messageBuilder: (context, id, message, status, run) =>
                        SizedBox(height: 60, child: Text('$id')),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: HeaderPanelStack(controller: stack),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (at == 50) {
          // A place the reader scrolled to. One a jump has just made stands
          // at the inset's edge and follows it (`ChatScrollView.topPadding`).
          await tester.drag(find.byType(ChatScrollView), const Offset(0, 80));
          await tester.pumpAndSettle();
        }

        Map<String, double> places() => {
          for (final element in find.byType(Text).evaluate())
            if (element.widget case Text(
              data: final String id,
            ) when int.tryParse(id) != null)
              id: tester.getTopLeft(find.byWidget(element.widget)).dy,
        };
        final before = places();
        expect(before, isNotEmpty);
        final least = stack.height.value;

        void still() {
          final now = places();
          for (final MapEntry(key: id, value: top) in before.entries) {
            if (now[id] case final seen?) expect(seen, top, reason: id);
          }
          expect(
            now.keys.toSet().intersection(before.keys.toSet()),
            isNotEmpty,
          );
        }

        for (final rows in [
          [pinned, playing],
          [pinned, playing, call],
          [pinned, playing],
          [pinned],
        ]) {
          stack.update(rows);
          for (var i = 0; i < 30; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            still();
            expect(stack.height.value, greaterThanOrEqualTo(least));
          }
        }
        expect(stack.height.value, least);
        expect(places(), before);
      });
    }
  }
}
