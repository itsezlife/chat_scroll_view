/// The message menu over a photo opened once: before it is opened it cannot
/// leave the chat, and the line it leaves is answered and deleted, never
/// selected.
///
/// **Seam:** `ChatScreen` over the composed dependencies.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuCard, ChatScrollView, ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:content_model/content_model.dart' show MediaLifetime;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const gone = 'Photo has expired';
  final back = find.byKey(const ValueKey('mpx-viewer-back'));

  Future<SoundScreenRig> pump(
    WidgetTester tester, {
    ChatDeliveryKind kind = ChatDeliveryKind.group,
  }) async {
    final rig = await SoundScreenRig.pump(
      tester,
      kind: kind,
      endsInPicture: MediaLifetime.once,
    );
    await rig.transfers();
    return rig;
  }

  Future<void> spend(WidgetTester tester, SoundScreenRig rig) async {
    await tester.tapAt(
      tester.getRect(rig.row(59)).topCenter + const Offset(0, 60),
    );
    await rig.settle();
    await tester.tap(back);
    await rig.settle(40);
    expect(find.text(gone), findsOneWidget);
    // The rows take one press in a while, by the real clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
  }

  // The rows of the open menu, in order.
  List<String> rows(WidgetTester tester) {
    final menu = find.byType(ChatMessageMenuCard);
    if (menu.evaluate().isEmpty) return const [];
    const known = {'Reply', 'Copy', 'Forward', 'Pin', 'Edit', 'Delete'};
    return [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: menu, matching: find.byType(Text)),
      ))
        if (known.contains(text.data)) text.data!,
    ];
  }

  ChatSelectionController selectionOf(WidgetTester tester) => tester
      .widget<ChatScrollView>(find.byType(ChatScrollView))
      .selectionController!;

  testWidgets('not opened yet, nothing of it leaves the chat', (tester) async {
    final rig = await pump(tester);
    final row = tester.getRect(rig.row(59));
    await tester.tapAt(Offset(row.right + 20, row.center.dy));
    await rig.settle();
    // Its caption is copied; the demo edits any message.
    expect(rows(tester), ['Reply', 'Copy', 'Pin', 'Edit', 'Delete']);
    await rig.leave();
  });

  testWidgets('not opened yet, a double press does not react to it', (
    tester,
  ) async {
    final rig = await pump(tester);
    Future<void> pressTwice(int message) async {
      final row = tester.getRect(rig.row(message));
      final beside = Offset(row.right + 20, row.center.dy);
      await tester.tapAt(beside);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(beside);
      await rig.settle(60);
      await rig.elsewhere((_) {});
    }

    bool isReacted(int message) =>
        rig.server
            .reactionsOf(SoundScreenRig.chat, message)
            ?.counts
            .isNotEmpty ??
        false;

    await pressTwice(58);
    expect(isReacted(58), isTrue);
    await pressTwice(59);
    expect(isReacted(59), isFalse);
    await rig.leave();
  });

  for (final (kind, entries) in [
    (ChatDeliveryKind.group, ['Reply', 'Pin', 'Delete']),
    (ChatDeliveryKind.privateChat, ['Reply', 'Delete']),
  ]) {
    testWidgets('its line in a ${kind.name} is answered and deleted', (
      tester,
    ) async {
      final rig = await pump(tester, kind: kind);
      await spend(tester, rig);
      await tester.tap(find.text(gone));
      await rig.settle();
      expect(rows(tester), entries);
      await rig.leave();
    });
  }

  testWidgets('a long press on its line opens its menu, and selects nothing', (
    tester,
  ) async {
    final rig = await pump(tester);
    await spend(tester, rig);
    await tester.longPress(find.text(gone));
    await rig.settle();
    expect(rows(tester), ['Reply', 'Pin', 'Delete']);
    final selection = selectionOf(tester);
    expect(selection.selectedIds, isEmpty);
    selection.startSelection(59);
    expect(selection.selectedIds, isEmpty);
    await rig.leave();
  });

  testWidgets('one that was selected as it went is selected no more', (
    tester,
  ) async {
    final rig = await pump(tester);
    final selection = selectionOf(tester)..startSelection(59);
    expect(selection.selectedIds, {59});
    await rig.elsewhere(
      (server) => server.openContent(SoundScreenRig.chat, [59]),
    );
    await rig.settle();
    expect(find.text(gone), findsOneWidget);
    expect(selection.selectedIds, isEmpty);
    await rig.leave();
  });
}
