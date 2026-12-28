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
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_selection_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/testing.dart';

import '../../../support/chat_actions_fake.dart';
import '../../../support/chat_actions_rig.dart';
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

class _Source extends ChatDataSource {
  _Source(Map<int, List<MediaItem>> media) {
    upsertMessages(<IChatMessage>[
      for (final MapEntry(key: id, value: items) in media.entries)
        ChatMessage$User(
          id: id,
          sender: 'User',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          content: '',
          media: items,
        ),
    ]);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

void main() {
  final media = {
    2: [_file('2.0')],
    3: [_file('3.0'), _file('3.1')],
  };

  late _Source source;
  late ChatActionsRig rig;
  late ChatSelectionController selection;
  late RecordingDiagnostics diagnostics;

  setUp(() {
    diagnostics = RecordingDiagnostics.install();
    source = _Source(media);
    addTearDown(source.dispose);
    selection = ChatSelectionController(chatId: 'chat-1');
    addTearDown(selection.dispose);
  });

  Future<void> pumpBar(WidgetTester tester, ChatSaveEntries entries) async {
    rig = ChatActionsRig(source, selection: selection, entries: entries);
    final actions = ChatSelectionActions(
      selection: selection,
      l10n: () => TestL10n.en,
      actions: rig.actions,
      onOutcome: rig.hear,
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
    final batch = rig.saver.contentBatches.single;
    expect(batch.requests, hasLength(3));
    expect(batch.destination, ChatSaveWiring.downloads);
    expect(selection.isSelectionMode, isFalse, reason: 'a save ends it');
    await tester.pump(ChatMediaSaves.guardWindow);
  });

  testWidgets('protection turning on takes the save away live', (tester) async {
    await pumpBar(tester, ChatSaveEntries.android);
    expect(save, findsOneWidget);

    rig.rights.set(
      const ChatCapabilities(protection: ChatProtection(save: false)),
    );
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
      actions: ChatActions$Fake(
        selectionSave: (_) {
          asked++;
          return ChatSaveEntries.android.selection;
        },
      ),
      onOutcome: (_) {},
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
