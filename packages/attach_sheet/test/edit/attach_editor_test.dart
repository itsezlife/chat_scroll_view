/// The attach editor: an accepted edit on the attach items, its files, and
/// what a send waits for.
///
/// **Seam:** `AttachEditor` over a selection, with real files in a temporary
/// directory and a fake encoder.
library;

import 'dart:async';
import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart' show AttachItems;
import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

import 'attach_edit_driver.dart';

final _photo = FakeMediaLibrary.assetAt(0);
final AttachItem _item = AttachPickerSelection.itemOf(_photo);

void main() {
  testWidgets('an edited photo joins the selection with its edit; the source '
      'stays and its lease is given back', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final before = File(d.picture).readAsBytesSync();
    final editor = d.editor();

    await d.edit(editor, _photo);

    final item = d.selection.items.single;
    expect(item.id, _item.id);
    expect(item.source, _item.source);
    expect(item.isEdited, isTrue);
    final file = AttachEditResults.fileOf(item.derived?.localKey)!;
    expect(item.derived?.thumbnailKey, item.derived?.localKey);
    expect(item.edits!.files, contains(EditFile(file.value)));
    expect(d.names, contains(file.value));
    await tester.pump();
    expect(d.library.lent, 0);
    expect(File(d.picture).readAsBytesSync(), before);
  });

  testWidgets('a selected photo is updated in its place, a second edit '
      "replaces the first and the first's files go", (tester) async {
    final d = await AttachEditDriver.create(tester);
    d.selection
      ..toggle(_item)
      ..toggle(AttachItems.photo('other'));
    final editor = d.editor();
    await d.edit(editor, _photo);
    final first = d.selection.items.first.edits!.files.toSet();

    await d.edit(editor, _photo);

    expect(d.selection.length, 2);
    final second = d.selection.items.first.edits!.files.toSet();
    expect(second.intersection(first), isEmpty);
    await d.until(() => !d.names.contains(first.first.name));
    expect(d.names, {for (final file in second) file.name});
  });

  testWidgets('a deselected photo joins again edited; dropped, as it was '
      'picked', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final editor = d.editor();
    await d.edit(editor, _photo);
    d.selection.remove(_item.id);
    expect(editor.edited(_item).isEdited, isTrue);

    editor.drop(_item);
    expect(editor.edited(_item), _item);
    await d.until(() => d.names.isEmpty);
  });

  testWidgets('a full selection refuses the edited photo and the refusal is '
      'told', (tester) async {
    final d = await AttachEditDriver.create(tester);
    for (var i = 0; i < 100; i++) {
      d.selection.toggle(AttachItems.photo('p$i'));
    }
    final told = <AttachRefusal>[];
    final editor = d.editor()..onRefused = (_, reason) => told.add(reason);

    await d.edit(editor, _photo);

    expect(told, [AttachRefusal.capReached]);
    expect(editor.edited(_item).isEdited, isTrue);
  });

  testWidgets('settled waits for the file of an accepted edit, and for '
      'nothing when nothing is under way', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final editor = d.editor();
    expect(await editor.settled, isTrue);

    await d.draw(editor, _photo);
    d.encoder.inner.hold = true;
    d.surfaceOf(editor).accept();
    await d.until(() => d.encoder.inner.requests.isNotEmpty, without: editor);
    bool? finished;
    unawaited(editor.settled.then((value) => finished = value));
    await tester.pump();
    expect(finished, isNull);
    expect(d.selection.isEmpty, isTrue);

    d.encoder.inner
      ..hold = false
      ..answerHeld();
    await d.until(() => finished != null, without: editor);
    expect(finished, isTrue);
    expect(d.selection.items.single.isEdited, isTrue);
  });

  testWidgets('an edit that cannot be made settles false and nothing is '
      'selected', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final editor = d.editor();
    await d.draw(editor, _photo);
    d.encoder.inner
      ..hold = true
      ..failure = const PixelEncodeFailed('disk');
    d.surfaceOf(editor).accept();
    await d.until(() => d.encoder.inner.requests.isNotEmpty, without: editor);
    bool? finished;
    unawaited(editor.settled.then((value) => finished = value));
    d.encoder.inner
      ..hold = false
      ..answerHeld();
    await d.until(() => finished != null, without: editor);
    expect(finished, isFalse);
    expect(d.selection.isEmpty, isTrue);
    // The editor's own notice goes.
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('dispose deletes what nothing names and keeps what was sent', (
    tester,
  ) async {
    final d = await AttachEditDriver.create(tester);
    final editor = d.editor();
    await d.edit(editor, _photo);
    await d.edit(editor, FakeMediaLibrary.assetAt(1));
    d.sent = d.selection.items.first.edits!.files.toSet();

    await d.real(editor.dispose);

    expect(d.names, {for (final file in d.sent) file.name});
  });

  testWidgets('a restored draft opens with its last edit, from the untouched '
      'original', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final first = d.editor();
    await d.edit(first, _photo);
    final kept = d.selection.items;
    d.sent = kept.single.edits!.files.toSet();
    await d.real(first.dispose);
    d.selection = AttachSelection(
      policy: const AttachPolicy.android(),
      limits: const AttachLimits(),
    )..restoreDraft(AttachDraft(items: kept));

    final editor = d.editor();
    expect(
      editor.picker.pictureOf(PickerCaptureKeys.keyOf(_photo))?.key.encoded,
      kept.single.derived!.localKey,
    );
    await d.draw(editor, _photo);
    expect(
      d.surfaceOf(editor).session.recipe.value?.paint?.items,
      hasLength(2),
      reason: 'the shape of the first visit and the one just drawn',
    );
  });

  testWidgets('a photo picked as a file is edited in a route of its own, one '
      'at a time', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final file = AttachItem(
      id: const AttachItemId('file:1'),
      source: AttachSource.file(d.picture),
      kind: AttachKind.photo,
      facts: const AttachFacts(name: 'a.png', mimeType: 'image/png'),
    );
    d.selection.toggle(file);
    final editor = d.editor();
    expect(editor.canOpen(file), isTrue);
    expect(editor.canOpen(_item), isFalse);
    expect(editor.canOpen(AttachItems.file('doc')), isFalse);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(size: Size(800, 600)),
          child: _Navigator(),
        ),
      ),
    );
    final context = tester.element(find.byKey(const ValueKey('home')));
    final open = editor.open(context, file);
    unawaited(editor.open(context, file));
    await d.editInRoute(editor);
    expect(await open, isTrue);
    expect(d.selection.items.single.isEdited, isTrue);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home')), findsOneWidget);
  });

  testWidgets('a new text is as large as the policy has it', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final sizes = <double>[];
    for (final (policy, entities) in [
      (EditPolicy.$Android, EntitiesPolicy.$Android),
      (EditPolicy.$Desktop, EntitiesPolicy.$Desktop),
    ]) {
      final editor = d.editor();
      expect(
        editor.picker.enter(
          _photo,
          EditTool.brush,
          page: d.page,
          policy: policy,
        ),
        isTrue,
      );
      await d.until(() => d.isInTool(editor), without: editor);
      final session = d.surfaceOf(editor).session;
      session.entities.addText();
      final text = session.entities.selected! as EditEntity$Text;
      expect(
        text.size,
        closeTo(entities.textSizesOn(session.entities.source).first, 1e-5),
      );
      sizes.add(text.size);
      d.surfaceOf(editor).cancel();
      await d.until(
        () => editor.picker.state.value is PickerEditState$Idle,
        without: editor,
      );
    }
    expect(sizes.last, lessThan(sizes.first * .7));
  });
}

class _Navigator extends StatelessWidget {
  const _Navigator();

  @override
  Widget build(BuildContext context) => Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => const SizedBox.expand(key: ValueKey('home')),
    ),
  );
}
