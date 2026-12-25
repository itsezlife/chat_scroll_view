/// The selection's save in the header: offered on Android over a selection
/// of files, one job for a burst of taps, and gone as soon as protection
/// turns on.
///
/// **Seam:** the chat's header over [ChatSelectionActions] over a real
/// [ChatSelectionController], its save a [ChatMediaSaves] over a
/// [FakeMediaSaver].
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_selection_actions.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_library/testing.dart';

import '../../../support/selection_header.dart';

import '../../../support/test_l10n.dart';

MediaItem _file(String id) => MediaItem(
  id: MediaItemId(id),
  kind: MediaItemKind.file,
  descriptor: ContentDescriptor(
    key: ContentKey.document('doc-$id'),
    fileName: 'file-$id.pdf',
    mimeType: 'application/pdf',
  ),
);

final Finder save = find.byKey(
  ChatHeader.actionKey(ChatSelectionActions.saveId),
);

void main() {
  final media = {
    2: [_file('2.0')],
    3: [_file('3.0'), _file('3.1')],
  };

  late FakeMediaSaver saver;
  late ChatProtection protection;
  late ChatSelectionController selection;
  late ChatMediaSaves saves;
  late RecordingDiagnostics diagnostics;

  setUp(() {
    diagnostics = RecordingDiagnostics.install();
    saver = FakeMediaSaver();
    protection = const ChatProtection();
    selection = ChatSelectionController(chatId: 'chat-1');
    addTearDown(selection.dispose);
  });

  Future<void> pumpBar(WidgetTester tester, ChatSaveEntries entries) async {
    saves = ChatMediaSaves(
      saver: saver,
      chatId: const ChatId('chat-1'),
      entries: entries,
      mediaOf: (id) => media[id] ?? const [],
      allowedOf: (id, item) => MediaItemAction.allowedItemActions(
        item,
        protection: protection,
        messageProtected: false,
      ),
      reportDenied: (_) {},
    );
    addTearDown(saves.dispose);
    final actions = ChatSelectionActions(
      selection: selection,
      l10n: () => TestL10n.en,
      saveEntryOf: saves.selectionEntryOf,
      onSave: (entry) => saves.saveSelection(selection.selectedIds, entry),
    );
    addTearDown(actions.dispose);
    await tester.pumpWidget(selectionHeader(actions));
    selection
      ..startSelection(2)
      ..replaceSelectedIds({2, 3});
    await tester.pumpAndSettle();
  }

  testWidgets('Android saves the selected files to Downloads as one job, '
      'once for a burst of taps', (tester) async {
    await pumpBar(tester, ChatSaveEntries.android);
    expect(save, findsOneWidget);
    expect(tester.getSemantics(save).label, 'Save to Downloads');

    for (var tap = 0; tap < 5; tap++) {
      await tester.tap(save);
      await tester.pump(const Duration(milliseconds: 40));
    }
    final batch = saver.contentBatches.single;
    expect(batch.requests, hasLength(3));
    expect(batch.destination, ChatSaveWiring.downloads);
    expect(diagnostics.whereOp(ChatSaveOp.saveDropped), hasLength(4));
    await tester.pump(ChatMediaSaves.guardWindow);
  });

  testWidgets('protection turning on takes the save away live', (tester) async {
    await pumpBar(tester, ChatSaveEntries.android);
    expect(save, findsOneWidget);

    protection = const ChatProtection(save: false);
    // What the chat's protection host does on a change.
    selection.reapplyCanCopy();
    // It fades out, then the pill closes up over it.
    await tester.pumpAndSettle();
    expect(save, findsNothing);
    expect(diagnostics.whereOp(ChatSaveOp.entriesHidden).single.fields, {
      'why': 'protection',
      'live': true,
    });
  });

  testWidgets('the header asks for its entry when the selection changes, '
      'never from a frame of its build', (tester) async {
    var asked = 0;
    final actions = ChatSelectionActions(
      selection: selection,
      l10n: () => TestL10n.en,
      saveEntryOf: (ids) {
        asked++;
        return ChatSaveEntries.android.selection;
      },
      onSave: (_) {},
    );
    addTearDown(actions.dispose);
    await tester.pumpWidget(selectionHeader(actions));
    selection.startSelection(2);
    // The header's mode comes in over many frames, each a build.
    await tester.pumpAndSettle();
    final afterStart = asked;
    expect(afterStart, lessThanOrEqualTo(1));

    selection.replaceSelectedIds({2, 3});
    await tester.pumpAndSettle();
    expect(asked, afterStart + 1, reason: 'one ask per selection change');
  });

  testWidgets('iOS and desktop offer no selection save', (tester) async {
    for (final entries in [ChatSaveEntries.iOS, ChatSaveEntries.desktop]) {
      await pumpBar(tester, entries);
      expect(save, findsNothing);
      selection.clear();
      await tester.pumpAndSettle();
    }
  });
}
