/// What a host changes of a confirm box, or builds its own from: the keys, the
/// send with its preparation, the hand on an album.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:content_model/content_model.dart' show RichText;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show PreparedKind, PreparedMedia;
import 'package:mpx_editor/mpx_editor.dart' show EditKeys;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import 'confirm_box_driver.dart';

base class _Policy extends AttachSheetPolicy$Desktop {
  const _Policy(this.confirmBox);

  @override
  final ConfirmBoxStyle confirmBox;
}

const PreparedMedia _made = PreparedMedia(
  kind: PreparedKind.photo,
  path: '/out/a.jpg',
  isOriginal: false,
  byteSize: 100,
);

ConfirmBoxController _box({
  AttachPreparation? preparation,
  List<IntakeFile>? files,
}) {
  final box = ConfirmBoxController(
    policy: const AttachSheetPolicy.desktop(),
    selection: AttachSelection(
      policy: const AttachPolicy.desktop(),
      limits: const AttachLimits(),
    ),
    intake: FakeFileIntake(),
    initialCaption: const RichText.plain('hi'),
    preparation: preparation,
  )..addFiles(files ?? [ConfirmBoxRig.photo('a.jpg')]);
  addTearDown(box.dispose);
  return box;
}

void main() {
  group('keys', () {
    List<ConfirmBoxShortcut> of(
      LogicalKeyboardKey key,
      Set<LogicalKeyboardKey> held, {
      required bool isApple,
    }) => [
      ...ConfirmBoxShortcut.of(
        KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.f1,
          logicalKey: key,
          timeStamp: Duration.zero,
        ),
        held: held,
        isApple: isApple,
      ),
    ];

    test('the stock ones, on every system', () {
      final control = {LogicalKeyboardKey.controlLeft};
      final meta = {LogicalKeyboardKey.metaRight};
      final shift = {LogicalKeyboardKey.shiftLeft};
      const o = LogicalKeyboardKey.keyO;
      const e = LogicalKeyboardKey.keyE;
      for (final isApple in [true, false]) {
        final command = isApple ? meta : control;
        final other = isApple ? control : meta;
        expect(of(LogicalKeyboardKey.escape, {}, isApple: isApple), [
          ConfirmBoxShortcut.cancel,
        ]);
        for (final key in [
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.numpadEnter,
        ]) {
          expect(of(key, {}, isApple: isApple), [ConfirmBoxShortcut.submit]);
          expect(of(key, shift, isApple: isApple), isEmpty);
        }
        expect(of(o, command, isApple: isApple), [
          ConfirmBoxShortcut.add,
          ConfirmBoxShortcut.itemMenu,
        ]);
        expect(of(e, command, isApple: isApple), [ConfirmBoxShortcut.editItem]);
        expect(of(o, other, isApple: isApple), isEmpty);
        expect(of(o, {}, isApple: isApple), isEmpty);
      }
    });

    testWidgets('a host gives one other keys, and takes one away', (
      tester,
    ) async {
      final style = ConfirmBoxStyle.$Desktop.copyWith(
        shortcuts: {
          ...ConfirmBoxShortcut.standard,
          ConfirmBoxShortcut.cancel: const [],
          ConfirmBoxShortcut.submit: const [EditKeys(LogicalKeyboardKey.f2)],
        },
      );
      expect(style, isNot(ConfirmBoxStyle.$Desktop));
      expect(
        style.copyWith(shortcuts: {...ConfirmBoxShortcut.standard}),
        ConfirmBoxStyle.$Desktop,
      );
      final rig = await ConfirmBoxRig.open(
        tester,
        policy: _Policy(style),
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(rig.outcome, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      expect(rig.outcome, isA<AttachOutcome$Send>());
    });
  });

  group("a host's own box", () {
    testWidgets('sends what was prepared, and ends once', (tester) async {
      final prepared = Completer<PreparedMedia>();
      final box = _box(
        preparation: AttachPreparation(prepare: (_, _) => prepared.future),
      );
      expect(box.isOpen, isFalse);
      final outcomes = <AttachOutcome>[];
      box.onOutcome = outcomes.add;
      expect(box.isOpen, isTrue);
      box.submit.run();
      await tester.pump();
      expect(box.preparing.value, 0);
      expect(outcomes, isEmpty);
      prepared.complete(_made);
      await tester.pump();
      expect(box.preparing.value, isNull);
      final sent = outcomes.single;
      expect(
        sent,
        isA<AttachOutcome$Send>().having(
          (it) => it.prepared.values,
          'prepared',
          [_made],
        ),
      );
      box.cancel();
      expect(outcomes, [sent]);
      box.onOutcome = null;
      expect(box.isOpen, isFalse);
    });

    testWidgets('given up while it prepares, nothing is sent after', (
      tester,
    ) async {
      final prepared = Completer<PreparedMedia>();
      final box = _box(
        preparation: AttachPreparation(prepare: (_, _) => prepared.future),
      );
      final outcomes = <AttachOutcome>[];
      box
        ..onOutcome = outcomes.add
        ..submit.run();
      await tester.pump();
      box.cancel();
      prepared.complete(_made);
      await tester.pump();
      expect(outcomes, [const AttachOutcome.cancelled(RichText.plain('hi'))]);
    });
  });

  testWidgets('the hand on an album runs its clock and moves the item in the '
      'selection', (tester) async {
    final box = _box(
      files: [
        for (final name in ['a', 'b', 'c']) ConfirmBoxRig.photo('$name.jpg'),
      ],
    );
    List<String?> names() => [
      for (final item in box.selection.items) item.facts.name,
    ];
    // The last two of the box, beside each other, 50 down the screen.
    final ids = [for (final item in box.selection.items.skip(1)) item.id];
    final album = ConfirmBoxAlbum(ConfirmBoxGroupStyle.$Desktop)
      ..show(
        ids,
        const ConfirmBoxGroup(
          places: [
            Rect.fromLTWH(0, 0, 100, 100),
            Rect.fromLTWH(100, 0, 100, 100),
          ],
          height: 100,
        ),
      );
    addTearDown(album.dispose);
    final drag = ConfirmBoxAlbumDrag(
      album: album,
      selection: box.selection,
      vsync: tester,
      toGroup: (global) => global - const Offset(0, 50),
    );
    addTearDown(drag.dispose);

    drag.lift(ids.first, const Offset(50, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(album.lift, 1);
    drag.carry(const Offset(180, 100));
    expect(names(), ['a.jpg', 'b.jpg', 'c.jpg']);
    drag.drop();
    expect(names(), ['a.jpg', 'c.jpg', 'b.jpg']);
    await tester.pumpAndSettle();
    expect((album.held, album.lift), (null, 0));

    drag
      ..lift(ids.first, const Offset(50, 100))
      ..carry(const Offset(180, 100))
      ..cancel();
    await tester.pumpAndSettle();
    expect(names(), ['a.jpg', 'c.jpg', 'b.jpg']);
  });
}
