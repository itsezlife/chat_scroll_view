import 'dart:ui' show PointerDeviceKind;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_ui/mpx_ui.dart';

import 'confirm_box_rows_rig.dart';

const _long = 'quarterly-report-of-the-whole-company-with-notes-final.pdf';

void main() {
  final families = <(String, AttachSheetPolicy, double, double)>[
    ('desktop', ConfirmBoxRowsRig.desktop, 64, 44),
    ('web', ConfirmBoxRowsRig.web, 56, 48),
  ];

  Finder inRow(String name, Finder matching) =>
      find.descendant(of: ConfirmBoxRowsRig.row(name), matching: matching);

  for (final (family, policy, height, picture) in families) {
    group(family, () {
      testWidgets('a file is a row: its badge, its name and its size', (
        tester,
      ) async {
        await ConfirmBoxRowsRig.pump(
          tester,
          policy: policy,
          files: [ConfirmBoxRowsRig.file('notes.pdf')],
        );
        final row = tester.getRect(ConfirmBoxRowsRig.row('notes.pdf'));
        expect(row.height, height);
        final badge = tester.getRect(
          inRow('notes.pdf', find.byType(FileBadge)),
        );
        expect(badge.size, Size.square(picture));
        expect(badge.left, row.left);
        expect(badge.center.dy, row.center.dy);
        expect(inRow('notes.pdf', find.text('pdf')), findsOneWidget);
        expect(inRow('notes.pdf', find.text('notes.pdf')), findsOneWidget);
        expect(inRow('notes.pdf', find.text('1.5 KB')), findsOneWidget);
        expectChromeText(tester, within: ConfirmBoxRowsRig.row('notes.pdf'));
      });

      testWidgets("the badge takes the attach tokens' colour", (tester) async {
        const red = Color(0xFF123456);
        final tokens = AttachTokens.fromPalette(const ChromePalette.light());
        await ConfirmBoxRowsRig.pump(
          tester,
          policy: policy,
          files: [ConfirmBoxRowsRig.file('notes.pdf')],
          attach: tokens.copyWith(files: tokens.files.copyWith(badgeRed: red)),
        );
        expect(
          tester
              .widget<FileRow>(inRow('notes.pdf', find.byType(FileRow)))
              .tokens
              .badgeRed,
          red,
        );
      });

      testWidgets('a long name is cut in the middle, clear of the remove '
          'control', (tester) async {
        await ConfirmBoxRowsRig.pump(
          tester,
          policy: policy,
          files: [ConfirmBoxRowsRig.file(_long)],
        );
        final name = inRow(_long, find.textContaining('…'));
        final shown = tester.widget<Text>(name).data!;
        expect(shown, startsWith('quart'));
        expect(shown, endsWith('.pdf'));

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(ConfirmBoxRowsRig.row(_long)),
        );
        await tester.pump();
        expect(
          tester.getRect(name).right,
          lessThanOrEqualTo(
            tester.getRect(ConfirmBoxRowsRig.delete(_long)).left,
          ),
        );
      });

      testWidgets('remove takes its file only, also when tapped twice at '
          'once', (tester) async {
        final box = await ConfirmBoxRowsRig.pump(
          tester,
          policy: policy,
          files: [
            for (final name in ['a.pdf', 'b.zip', 'c.txt'])
              ConfirmBoxRowsRig.file(name),
          ],
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(ConfirmBoxRowsRig.row('a.pdf')),
        );
        await tester.pump();
        final remove = tester.getCenter(ConfirmBoxRowsRig.delete('a.pdf'));
        await tester.tapAt(remove);
        await tester.tapAt(remove);
        await tester.pump();
        expect(box.selection.items.map((i) => i.facts.name), [
          'b.zip',
          'c.txt',
        ]);
      });

      testWidgets('media sent as a document shows the host\'s picture over '
          'its badge, a document its tile', (tester) async {
        final asked = <String?>[];
        await ConfirmBoxRowsRig.pump(
          tester,
          policy: policy,
          asFiles: true,
          files: [
            ConfirmBoxRowsRig.file('photo.jpg', mimeType: 'image/jpeg'),
            ConfirmBoxRowsRig.file('notes.pdf'),
          ],
          thumbnail: (context, item) {
            asked.add(item.facts.name);
            return const ColoredBox(
              key: ValueKey('picture'),
              color: Color(0xFF00FF00),
            );
          },
        );
        expect(
          tester.getRect(find.byKey(const ValueKey('picture'))),
          tester.getRect(inRow('photo.jpg', find.byType(FileBadge))),
        );
        expect(asked.toSet(), {'photo.jpg'});
      });

      testWidgets('right to left, the badge stands at the right', (
        tester,
      ) async {
        await ConfirmBoxRowsRig.pump(
          tester,
          policy: policy,
          direction: TextDirection.rtl,
          files: [ConfirmBoxRowsRig.file('notes.pdf')],
        );
        expect(
          tester.getRect(inRow('notes.pdf', find.byType(FileBadge))).right,
          tester.getRect(ConfirmBoxRowsRig.row('notes.pdf')).right,
        );
      });

      testWidgets('a larger text scale grows the row', (tester) async {
        await ConfirmBoxRowsRig.pump(
          tester,
          policy: policy,
          textScaler: const TextScaler.linear(2),
          files: [ConfirmBoxRowsRig.file('notes.pdf')],
        );
        expect(
          tester.getSize(ConfirmBoxRowsRig.row('notes.pdf')).height,
          greaterThan(height),
        );
      });
    });
  }

  testWidgets('a row says its name and size, and takes the theme\'s colours', (
    tester,
  ) async {
    const palette = ChromePalette.dark();
    final semantics = tester.ensureSemantics();
    await ConfirmBoxRowsRig.pump(
      tester,
      policy: ConfirmBoxRowsRig.desktop,
      palette: palette,
      files: [ConfirmBoxRowsRig.file('notes.pdf')],
    );
    expect(find.bySemanticsLabel('notes.pdf, 1.5 KB'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('notes.pdf')).style!.color,
      palette.onSurface,
    );
    expect(
      tester.widget<Text>(find.text('1.5 KB')).style!.color,
      palette.onSurfaceMuted,
    );
    semantics.dispose();
  });
}
