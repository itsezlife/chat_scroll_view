/// The box of a message being edited: Save, no title, one item, an error line.
///
/// **Seam:** `ConfirmBox.show` over a `ConfirmBoxController` that is
/// replacing, by what is on the screen, the keys and the outcome.
library;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/testing.dart';

import 'confirm_box_driver.dart';

const _limits = AttachLimits(
  singleSelect: true,
  timerAllowed: false,
  scheduleAllowed: false,
  groupingAllowed: false,
);

Future<ConfirmBoxRig> _open(
  WidgetTester tester, {
  AttachLimits limits = _limits,
  FakeFileIntake? intake,
  ConfirmBoxWords? Function(AttachItem item, {required bool asFile})?
  saveDenial,
  bool isFile = false,
}) => ConfirmBoxRig.open(
  tester,
  limits: limits,
  isReplacing: true,
  intake: intake,
  saveDenial: saveDenial,
  // Without the particles of a hidden picture, which never settle.
  wrap: (app) =>
      ChromeMotionScope(speed: ChromeMotionSpeed.instant, child: app),
  files: [
    if (isFile) ConfirmBoxRig.doc('d.pdf') else ConfirmBoxRig.photo('a.jpg'),
  ],
);

Finder _key(String key) => find.byKey(ValueKey(key));
final Finder _menuButton = find.byWidgetPredicate(
  (widget) => switch (widget.key) {
    ValueKey<String>(:final value) => value.startsWith('confirm-box-menu-'),
    _ => false,
  },
);

String _error(WidgetTester tester) =>
    tester.widget<Text>(_key('confirm-box-error')).data!;

Future<void> _command(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'says Save, and has no title, Add, delete, Remember or send menu',
    (tester) async {
      await _open(tester);
      expectChromeText(tester, within: _key('confirm-box'));
      expect(
        find.descendant(of: _key('attach-send'), matching: find.text('Save')),
        findsOneWidget,
      );
      expect(_key('confirm-box-title'), findsNothing);
      expect(_key('confirm-box-more'), findsNothing);
      expect(_key('confirm-box-add'), findsNothing);
      expect(find.bySemanticsLabel('Delete'), findsNothing);
      final box = tester.getRect(_key('confirm-box'));
      final picture = tester.getRect(find.byType(SingleChildScrollView).first);
      expect(picture.top - box.top, 28);
      expect(tester.getSize(_menuButton), const Size.square(27));

      await tester.tap(_key('confirm-box-as-documents'));
      await tester.pumpAndSettle();
      expect(_key('confirm-box-remember'), findsNothing);

      await tester.tap(_key('attach-send'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('Send without sound'), findsNothing);
    },
  );

  testWidgets('the document switch goes with the save, and is absent where a '
      'file has no place', (tester) async {
    final rig = await _open(tester);
    await tester.tap(_key('confirm-box-as-documents'));
    await tester.pumpAndSettle();
    await tester.tap(_key('attach-send'));
    await tester.pumpAndSettle();
    final sent = rig.outcome! as AttachOutcome$Send;
    expect(sent.request.options.asFiles, isTrue);
  });

  testWidgets('a spoiler chosen in the menu covers the picture, by the button '
      'or the keys', (tester) async {
    final rig = await _open(tester);
    final id = rig.box.selection.items.single.id;
    expect(_key('confirm-box-cover-$id'), findsNothing);
    await _command(tester, LogicalKeyboardKey.keyO);
    await tester.tap(find.text('Hide with spoiler'));
    await tester.pumpAndSettle();
    expect(_key('confirm-box-cover-$id'), findsOneWidget);
    await tester.tap(_menuButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide with spoiler'));
    await tester.pumpAndSettle();
    expect(_key('confirm-box-cover-$id'), findsNothing);
  });

  testWidgets('the name of a file reaches to the one button beside it', (
    tester,
  ) async {
    final rig = await ConfirmBoxRig.open(
      tester,
      isReplacing: true,
      limits: _limits,
      files: [ConfirmBoxRig.doc('${'long ' * 40}.pdf')],
    );
    final id = rig.box.selection.items.single.id;
    final gap = rig.box.style.row.buttons?.gap ?? 0;
    expect(
      tester.getRect(_key('confirm-box-name-$id')).right,
      moreOrLessEquals(tester.getRect(_menuButton).left - gap, epsilon: 9),
    );
  });

  testWidgets('an item in an album has no document switch', (tester) async {
    await _open(
      tester,
      limits: const AttachLimits(
        singleSelect: true,
        groupingAllowed: false,
        sendAsFileAllowed: false,
      ),
    );
    expect(_key('confirm-box-as-documents'), findsNothing);
  });

  testWidgets('a denied save stays open and says why without moving the '
      'buttons; a change takes the words back, and Save works again', (
    tester,
  ) async {
    var isGone = true;
    final rig = await _open(
      tester,
      saveDenial: (_, {required asFile}) =>
          isGone ? (_) => 'The message was deleted' : null,
    );
    final save = tester.getRect(_key('attach-send'));
    expect(_error(tester), isEmpty);
    await tester.tap(_key('attach-send'));
    await tester.pumpAndSettle();
    expect(rig.outcome, isNull);
    expect(_error(tester), 'The message was deleted');
    expect(tester.getRect(_key('attach-send')), save);
    expect(
      tester.widget<Text>(_key('confirm-box-error')).style!.color,
      const ChromePalette.light().destructive,
    );

    rig.box.addFiles([ConfirmBoxRig.photo('b.jpg')]);
    await tester.pumpAndSettle();
    expect(_error(tester), isEmpty);

    isGone = false;
    await tester.tap(_key('attach-send'));
    await tester.pumpAndSettle();
    expect(rig.outcome, isA<AttachOutcome$Send>());
  });

  testWidgets('a burst of Save asks and saves once', (tester) async {
    var asked = 0;
    final rig = await _open(
      tester,
      saveDenial: (_, {required asFile}) {
        asked++;
        return null;
      },
    );
    final at = tester.getCenter(_key('attach-send'));
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(at);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    }
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(rig.outcome, isA<AttachOutcome$Send>());
  });

  testWidgets('a file brought in takes the place, under the same spoiler; '
      'several take none', (tester) async {
    final rig = await _open(tester);
    final items = rig.box.selection;
    items.update(items.items.single.id, (i) => i.copyWith(spoiler: true));
    rig.box.addFiles([ConfirmBoxRig.video('v.mp4')]);
    await tester.pumpAndSettle();
    expect(items.items.single.effectiveKind, AttachKind.video);
    expect(items.items.single.spoiler, isTrue);

    final before = items.items.single.id;
    rig.box.addFiles([
      ConfirmBoxRig.photo('b.jpg'),
      ConfirmBoxRig.photo('c.jpg'),
    ]);
    await tester.pumpAndSettle();
    expect(items.items.single.id, before);
    expect(_error(tester), ChromeStringsPresets.english.attach.box.oneFile);
  });

  testWidgets('the command key and O opens the menu of the item, not the file '
      'dialog', (tester) async {
    final intake = FakeFileIntake();
    final rig = await _open(tester, intake: intake);
    await _command(tester, LogicalKeyboardKey.keyO);
    final strings = ChromeStringsPresets.english.attach;
    expect(find.text(strings.replaceItem), findsOneWidget);
    expect(find.text(strings.enableSpoiler), findsOneWidget);
    expect(find.text(strings.deleteItem), findsNothing);
    await tester.tap(find.text(strings.enableSpoiler));
    await tester.pumpAndSettle();
    expect(rig.box.selection.items.single.spoiler, isTrue);
  });

  testWidgets('a file has its one button in the row', (tester) async {
    await _open(tester, isFile: true);
    expect(_menuButton, findsOneWidget);
    expect(find.bySemanticsLabel('Delete'), findsNothing);
  });

  testWidgets('fits a small window, right to left', (tester) async {
    await ConfirmBoxRig.open(
      tester,
      limits: _limits,
      isReplacing: true,
      window: const Size(320, 480),
      files: [ConfirmBoxRig.photo('a.jpg')],
      saveDenial: (_, {required asFile}) =>
          (_) => 'A long line of words that says why it was not saved ' * 3,
      wrap: (app) =>
          Directionality(textDirection: TextDirection.rtl, child: app),
    );
    await tester.tap(_key('attach-send'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('its parts change apart', () {
    const style = ConfirmBoxStyle.$Desktop;
    final edited = style.copyWith(
      edit: () => ConfirmBoxEditStyle.$Desktop.copyWith(checkTop: 3),
    );
    expect(edited, isNot(style));
    expect(edited.editing.check.skip, 3);
    expect(edited.editing.pill, ConfirmBoxEditStyle.$Desktop.pill);
    expect(ConfirmBoxStyle.$Web.editing, ConfirmBoxStyle.$Web);
  });
}
