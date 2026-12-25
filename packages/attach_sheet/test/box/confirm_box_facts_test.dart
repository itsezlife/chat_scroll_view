/// What the box reads out of the files it is given: how large their pictures
/// are and how long they play, before anything of them is drawn.
///
/// **Seam:** `ConfirmBox.show` over a controller with a reader of facts the
/// test answers.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart';

import 'confirm_box_driver.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

/// Answers when told to.
final class _Reader {
  final Map<AttachItemId, Completer<AttachFacts>> asked = {};
  final Map<AttachItemId, AttachItem> _items = {};

  Future<AttachFacts> read(AttachItem item) {
    _items[item.id] = item;
    return (asked[item.id] = Completer()).future;
  }

  void answer(String id, {AttachDimensions? size, Duration? length}) {
    final key = AttachItemId(id);
    asked[key]!.complete(
      _items[key]!.facts.measured(dimensions: size, duration: length),
    );
  }
}

/// One under another, each as tall as its ratio has it; squares until then.
ConfirmBoxGroup _layout(List<Size?> sizes, double width) {
  var top = 0.0;
  final places = <Rect>[];
  for (final size in sizes) {
    final height = size == null ? width : width * size.height / size.width;
    places.add(Rect.fromLTWH(0, top, width, height));
    top += height;
  }
  return ConfirmBoxGroup(places: places, height: top);
}

void main() {
  const wide = AttachDimensions(616, 308);

  Future<ConfirmBoxRig> open(
    WidgetTester tester,
    Future<AttachFacts> Function(AttachItem item) read, {
    String photos = 'a',
    bool hasVideo = false,
    bool settles = true,
  }) => ConfirmBoxRig.open(
    tester,
    files: [
      for (final name in photos.split('')) ConfirmBoxRig.photo('$name.jpg'),
      if (hasVideo) ConfirmBoxRig.video('v.mp4'),
    ],
    items: IntakeItems()..route(FakeFetcher()),
    readFacts: read,
    settles: settles,
    slots: ConfirmBoxSlots(
      groupLayout: _layout,
      thumbnail: (_, item) => const ColoredBox(color: Colors.green),
    ),
  );

  testWidgets('a video shows its length without being edited', (tester) async {
    final rig = await open(
      tester,
      (item) async => item.facts.measured(
        dimensions: wide,
        duration: const Duration(seconds: 83),
      ),
      photos: '',
      hasVideo: true,
    );
    expect(rig.box.selection.items.single.isEdited, isFalse);
    expect(
      find.descendant(
        of: _key('confirm-box-length-file:/v/v.mp4'),
        matching: find.text('1:23'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the box comes once its pictures are measured, each in its '
      'place from the first frame', (tester) async {
    final reader = _Reader();
    final rig = await open(tester, reader.read, photos: 'ab', settles: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(ConfirmBoxView), findsNothing);
    expect(rig.box.isOpen, isTrue, reason: 'what comes now joins it');

    reader
      ..answer('file:/p/a.jpg', size: wide)
      ..answer('file:/p/b.jpg', size: const AttachDimensions(308, 616));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.byType(ConfirmBoxView).evaluate().isEmpty) continue;
      expect(
        [
          for (final name in ['a', 'b'])
            tester.getSize(_key('confirm-box-thumb-file:/p/$name.jpg')).height,
        ],
        [154, 616],
      );
    }
    expect(find.byType(ConfirmBoxView), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('it does not wait long for a slow file', (tester) async {
    final reader = _Reader();
    final rig = await open(tester, reader.read, settles: false);
    await tester.pump(rig.box.style.wait);
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmBoxView), findsOneWidget);

    reader.answer('file:/p/a.jpg', size: const AttachDimensions(100, 50));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(_key('confirm-box-picture-file:/p/a.jpg')),
      const Size(100, 50),
    );
  });

  testWidgets('a file that cannot be read stays as it was picked', (
    tester,
  ) async {
    final rig = await open(
      tester,
      (item) => Future.error(const FormatException('no picture')),
    );
    expect(rig.box.selection.items.single.facts.dimensions, isNull);
    expect(find.byType(ConfirmBoxView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('what joins the open box is read too, one taken out meanwhile '
      'stays out', (tester) async {
    final reader = _Reader();
    final rig = await open(tester, reader.read, settles: false);
    reader.answer('file:/p/a.jpg', size: wide);
    await tester.pumpAndSettle();
    rig.box.addFiles([
      ConfirmBoxRig.photo('b.jpg'),
      ConfirmBoxRig.photo('c.jpg'),
    ]);
    rig.box.remove(const AttachItemId('file:/p/c.jpg'));
    reader
      ..answer('file:/p/b.jpg', size: wide)
      ..answer('file:/p/c.jpg', size: wide);
    await tester.pumpAndSettle();
    expect(
      [for (final item in rig.box.selection.items) item.facts.dimensions],
      [wide, wide],
    );
  });

  testWidgets('what is restored without its facts is read, what has them is '
      'not', (tester) async {
    AttachItem item(String name, {AttachDimensions? size}) => AttachItem(
      id: AttachItemId('file:/p/$name.jpg'),
      source: AttachSource.file('/p/$name.jpg'),
      kind: AttachKind.photo,
      facts: AttachFacts(name: '$name.jpg', dimensions: size),
    );
    final selection =
        AttachSelection(
            policy: const AttachPolicy.desktop(),
            limits: const AttachLimits(),
          )
          ..toggle(item('a'))
          ..toggle(item('b', size: wide));
    final reader = _Reader();
    await ConfirmBoxRig.open(
      tester,
      selection: selection,
      readFacts: reader.read,
      settles: false,
    );
    expect(reader.asked.keys, [const AttachItemId('file:/p/a.jpg')]);
    reader.answer('file:/p/a.jpg', size: wide);
    await tester.pumpAndSettle();
    expect(selection.items.first.facts.dimensions, wide);
  });
}
