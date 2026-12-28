/// A page with no shell around it.
///
/// **Seam:** [StandalonePanelPage] and the [PanelPageHost] it gives.
library;

import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_shell/panel_shell.dart';
import 'package:panel_shell/testing.dart';

void main() {
  StandalonePanelPage make({bool search = true}) {
    final page = StandalonePanelPage(
      id: 'one',
      capabilities: PageCapabilities(search: search),
    );
    addTearDown(page.dispose);
    return page;
  }

  test('its host is the active page, seen and at rest', () {
    final host = make().host;
    expect(host.pageId, 'one');
    expect(host.isActive.value, isTrue);
    expect(host.panelVisible.value, isTrue);
    expect(host.panelOpening.value, isFalse);
  });

  test('a pick is an event; nothing after the dispose', () {
    final page = make();
    final events = <PanelEvent>[];
    page.events.listen(events.add);
    const key = ContentKey.unicode('😀');
    page.host.pick(key, kind: SemanticKind.unicodeEmoji);
    expect(events, const [
      ContentPicked(key: key, kind: SemanticKind.unicodeEmoji),
    ]);

    page.dispose();
    page.host.pick(key, kind: SemanticKind.unicodeEmoji);
    page.closeSearch();
    expect(page.handleBack(), isFalse);
    expect(events, hasLength(1));
  });

  testWidgets('its field searches; back closes the search first', (
    tester,
  ) async {
    final page = make();
    await tester.pumpWidget(
      PanelShellTestScope(
        child: page.fieldScope(child: const PanelSearchField()),
      ),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'cat');
    expect(page.host.search.value.query, 'cat');
    page.releaseSearchFocus();
    expect(page.host.search.value.isOpen, isTrue);
    expect(page.host.search.value.wantsFocus, isFalse);

    expect(page.handleBack(), isTrue);
    expect(page.host.search.value.isOpen, isFalse);
    expect(page.handleBack(), isFalse);
    await tester.pumpAndSettle();
  });
}
