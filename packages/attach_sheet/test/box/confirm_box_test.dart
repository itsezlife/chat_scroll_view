import 'dart:async';
import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' as content;
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart'
    show
        AssetCacheProvider,
        AssetCacheScope,
        AssetView,
        PlaybackClock,
        PreparationIntent,
        PreparationIntent$Photo,
        PreparedKind,
        PreparedMedia;
import 'package:mpx_core/testing.dart'
    show FakeAssetProducer, FakeFetcher, ManualPlaybackTickSource;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart' show FileBadge;

import '../edit/attach_edit_driver.dart';

import 'confirm_box_driver.dart';

Finder _icon(ChromeIconId id) =>
    find.byWidgetPredicate((widget) => widget is ChromeIcon && widget.id == id);

final PaintPattern _paintsPress = paints..circle();

void main() {
  testWidgets('with every file refused there is nothing to open', (
    tester,
  ) async {
    final rig = await ConfirmBoxRig.open(
      tester,
      files: [
        const IntakeFile(
          source: IntakeSource.path('/d/empty.txt'),
          name: 'empty.txt',
          size: 0,
        ),
      ],
    );
    expect(find.byType(ConfirmBoxView), findsNothing);
    expect(rig.outcome, isA<AttachOutcome$Cancelled>());
  });

  group('titles', () {
    testWidgets('desktop', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      expect(rig.title, 'Send photo');
      expectChromeText(tester, within: find.byType(ConfirmBoxView));
      rig.box.addFiles([
        ConfirmBoxRig.photo('b.jpg'),
        ConfirmBoxRig.photo('c.jpg'),
      ]);
      await tester.pump();
      expect(rig.title, '3 photos selected');
      rig.box.addFiles([ConfirmBoxRig.doc('d.pdf')]);
      await tester.pump();
      expect(rig.title, '4 files selected');
    });

    testWidgets('web', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        policy: const AttachSheetPolicy.web(),
        attachPolicy: const AttachPolicy.web(),
        files: [
          ConfirmBoxRig.photo('a.jpg'),
          ConfirmBoxRig.photo('b.jpg'),
          ConfirmBoxRig.photo('c.jpg'),
        ],
      );
      expect(rig.title, 'Send 3 Photos');
      rig.box.addFiles([ConfirmBoxRig.video('v.mp4')]);
      await tester.pump();
      expect(rig.title, 'Send 4 Files');
    });

    // What a box says it does with one item: sent, or in a sent one's place.
    const gif = IntakeFile(
      source: IntakeSource.path('/g/g.gif'),
      name: 'g.gif',
      size: 900,
      mimeType: 'image/gif',
    );
    final table = [
      (ConfirmBoxRig.photo('a.jpg'), false, 'Replace with photo'),
      (ConfirmBoxRig.video('v.mp4'), false, 'Replace with video'),
      (gif, false, 'Replace with GIF'),
      (ConfirmBoxRig.doc('d.pdf'), false, 'Replace with file'),
      (ConfirmBoxRig.photo('a.jpg'), true, 'Replace with file'),
    ];
    for (final (policy, attachPolicy) in const [
      (_TitledDesktop(), AttachPolicy.desktop()),
      (AttachSheetPolicy.web(), AttachPolicy.web()),
    ]) {
      for (final (file, asFiles, title) in table) {
        testWidgets('replacing with ${file.name}, as a file: $asFiles, '
            '${policy.confirmBox!.titles.name}', (tester) async {
          final rig = await ConfirmBoxRig.open(
            tester,
            policy: policy,
            attachPolicy: attachPolicy,
            limits: const AttachLimits(singleSelect: true),
            isReplacing: true,
            files: [file],
          );
          rig.box.asFiles = asFiles;
          await tester.pump();
          expect(rig.title, title);
        });
      }
    }
  });

  group('pictures', () {
    Future<ConfirmBoxRig> openRouted(
      WidgetTester tester,
      List<IntakeFile> files,
    ) {
      final clock = PlaybackClock(ticks: ManualPlaybackTickSource());
      final scope = AssetCacheScope(
        producer: FakeAssetProducer(),
        clock: clock,
      );
      addTearDown(() {
        scope.dispose();
        clock.dispose();
      });
      return ConfirmBoxRig.open(
        tester,
        files: files,
        items: IntakeItems()..route(FakeFetcher()),
        wrap: (app) => AssetCacheProvider(scope: scope, child: app),
      );
    }

    Set<Object?> drawn(WidgetTester tester) => {
      for (final view in tester.widgetList<AssetView>(find.byType(AssetView)))
        view.content,
    };

    testWidgets('a photo and a video are drawn by the pipeline as they were '
        'picked, alone, in a group and as files; a document has its icon', (
      tester,
    ) async {
      final rig = await openRouted(tester, [ConfirmBoxRig.photo('a.jpg')]);
      final items = rig.box.items;
      Object keyOf(int i) =>
          items.pictureOf(rig.box.selection.items.elementAt(i))!.key;
      expect(drawn(tester), {keyOf(0)});
      expect(find.byKey(const ValueKey('confirm-box-edited')), findsNothing);

      rig.box.addFiles([
        ConfirmBoxRig.video('b.mp4'),
        ConfirmBoxRig.doc('c.pdf'),
      ]);
      await tester.pump();
      expect(drawn(tester), {keyOf(0), keyOf(1)});
      expect(find.byType(FileBadge), findsOneWidget);

      rig.box.asFiles = true;
      await tester.pump();
      expect(drawn(tester), {keyOf(0), keyOf(1)});
    });
  });

  group('blocks', () {
    testWidgets('a media group goes to the host layout, files to rows', (
      tester,
    ) async {
      const places = [
        Rect.fromLTWH(0, 0, 200, 90),
        Rect.fromLTWH(202, 0, 40, 90),
      ];
      await ConfirmBoxRig.open(
        tester,
        files: [
          ConfirmBoxRig.photo('a.jpg'),
          ConfirmBoxRig.video('b.mp4'),
          ConfirmBoxRig.doc('c.pdf'),
        ],
        slots: ConfirmBoxSlots(
          groupLayout: (sizes, width) {
            expect(sizes, [null, null]);
            expect(width, 308);
            return const ConfirmBoxGroup(places: places, height: 90);
          },
        ),
      );
      final group = tester.getRect(
        find.byKey(const ValueKey('confirm-box-strip')),
      );
      expect(group.height, 90);
      for (final (index, id) in ['file:/p/a.jpg', 'file:/v/b.mp4'].indexed) {
        expect(
          tester.getRect(find.byKey(ValueKey('confirm-box-thumb-$id'))),
          places[index].shift(group.topLeft),
        );
        // The box keeps its buttons on every picture.
        expect(find.byKey(ValueKey('confirm-box-menu-$id')), findsOneWidget);
      }
      expect(
        find.byKey(const ValueKey('confirm-box-row-file:/d/c.pdf')),
        findsOneWidget,
      );
    });

    testWidgets('without a layout, a strip of thumbs', (tester) async {
      await ConfirmBoxRig.open(
        tester,
        files: [ConfirmBoxRig.photo('a.jpg'), ConfirmBoxRig.photo('b.jpg')],
      );
      expect(find.byKey(const ValueKey('confirm-box-strip')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('confirm-box'))).width,
        364,
      );
    });
  });

  group('desktop options', () {
    testWidgets('Group items needs two; Remember shows after a change', (
      tester,
    ) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      expect(find.byKey(const ValueKey('confirm-box-group')), findsNothing);
      expect(
        find.byKey(const ValueKey('confirm-box-as-documents')),
        findsOneWidget,
      );
      rig.box.addFiles([ConfirmBoxRig.photo('b.jpg')]);
      await tester.pump();
      expect(find.byKey(const ValueKey('confirm-box-group')), findsOneWidget);
      expect(find.byKey(const ValueKey('confirm-box-remember')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('confirm-box-group')));
      await tester.pump();
      expect(rig.box.panel.options.value.grouped, isFalse);
      expect(
        find.byKey(const ValueKey('confirm-box-remember')),
        findsOneWidget,
      );
    });

    testWidgets('Remember keeps the choice app-wide; without it nothing', (
      tester,
    ) async {
      final storage = FakeKeyValueStore();
      final store = SendOptionStore(
        storage,
        policy: const AttachPolicy.desktop(),
      );
      final rig = await ConfirmBoxRig.open(
        tester,
        store: store,
        files: [ConfirmBoxRig.photo('a.jpg'), ConfirmBoxRig.photo('b.jpg')],
      );
      await tester.tap(find.byKey(const ValueKey('confirm-box-group')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('confirm-box-remember')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('attach-send')));
      await tester.pumpAndSettle();
      expect(rig.outcome, isA<AttachOutcome$Send>());
      expect(
        storage.entries['attach_model:grouped'],
        const content.StoredValue('false', version: 1),
      );
    });

    testWidgets('a controller disposed once the box is gone is drawn no more, '
        'whatever rebuilds the box on its way out', (tester) async {
      final box = ConfirmBoxController(
        policy: const AttachSheetPolicy.desktop(),
        selection: AttachSelection(
          policy: const AttachPolicy.desktop(),
          limits: const AttachLimits(),
        ),
        host: const AttachSheetHost(),
        intake: FakeFileIntake(),
      )..addFiles([ConfirmBoxRig.photo('a.jpg')]);
      var gone = 0;
      late BuildContext home;
      final palette = ValueNotifier(const ChromePalette.light());
      addTearDown(palette.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => ValueListenableBuilder(
            valueListenable: palette,
            builder: (context, value, _) => ChromeThemeScope(
              palette: value,
              child: ChromeStringsScope(
                strings: ChromeStringsPresets.english,
                child: child!,
              ),
            ),
          ),
          home: Builder(
            builder: (context) {
              home = context;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      AttachOutcome? outcome;
      unawaited(
        ConfirmBox.show(
          home,
          controller: box,
          onGone: () {
            gone++;
            box.dispose();
          },
        ).then((value) => outcome = value),
      );
      await tester.pumpAndSettle();
      Navigator.of(home).pop();
      await tester.pump();
      expect(outcome, isA<AttachOutcome$Cancelled>());
      expect(gone, 0);
      palette.value = const ChromePalette.dark();
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(gone, 1);
      expect(find.byType(ConfirmBoxView), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a choice the rights forbid reverts', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        limits: const AttachLimits(sendAsFileAllowed: false),
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      rig.box.asFiles = true;
      expect(rig.box.panel.options.value.asFiles, isFalse);
    });
  });

  testWidgets('a box of one item takes the first of the files, and the next '
      'one in its place', (tester) async {
    final rig = await ConfirmBoxRig.open(
      tester,
      limits: const AttachLimits(singleSelect: true),
      files: [ConfirmBoxRig.photo('a.jpg'), ConfirmBoxRig.photo('b.jpg')],
    );
    String? only() => rig.box.selection.items.single.facts.name;
    expect(only(), 'a.jpg');
    rig.box.addFiles([
      ConfirmBoxRig.photo('c.jpg'),
      ConfirmBoxRig.photo('d.jpg'),
    ]);
    expect(only(), 'c.jpg');
  });

  testWidgets('a box that takes no media takes a photo as a file', (
    tester,
  ) async {
    final rig = await ConfirmBoxRig.open(
      tester,
      limits: const AttachLimits(allowedKinds: {AttachKind.file}),
      files: [ConfirmBoxRig.photo('a.jpg')],
    );
    expect(rig.box.selection.items.single.kind, AttachKind.file);
  });

  testWidgets('dragging a thumb reorders the selection', (tester) async {
    final rig = await ConfirmBoxRig.open(
      tester,
      files: [
        ConfirmBoxRig.photo('a.jpg'),
        ConfirmBoxRig.photo('b.jpg'),
        ConfirmBoxRig.photo('c.jpg'),
      ],
    );
    final first = find.byKey(const ValueKey('confirm-box-thumb-file:/p/a.jpg'));
    final width = tester.getSize(first).width;
    await tester.drag(
      first,
      Offset(width * 2 + 10, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(rig.box.selection.items.map((i) => i.facts.name), [
      'b.jpg',
      'c.jpg',
      'a.jpg',
    ]);
  });

  testWidgets('delete removes an item; the last one closes with the caption', (
    tester,
  ) async {
    final rig = await ConfirmBoxRig.open(
      tester,
      caption: const content.RichText.plain('draft'),
      files: [ConfirmBoxRig.doc('a.pdf'), ConfirmBoxRig.doc('b.pdf')],
    );
    await tester.tap(
      find.byKey(const ValueKey('confirm-box-delete-file:/d/a.pdf')),
    );
    await tester.pumpAndSettle();
    expect(rig.box.selection.length, 1);
    await tester.tap(
      find.byKey(const ValueKey('confirm-box-delete-file:/d/b.pdf')),
    );
    await tester.pumpAndSettle();
    expect(
      rig.outcome,
      const AttachOutcome.cancelled(content.RichText.plain('draft')),
    );
  });

  testWidgets('a file put in the place of another is held against the limit', (
    tester,
  ) async {
    final host = _Refusals();
    final rig = await ConfirmBoxRig.open(
      tester,
      host: host,
      limits: const AttachLimits(fileSizeLimit: 1000),
      intake: FakeFileIntake()
        ..enqueuePick([
          const IntakeFile(
            source: IntakeSource.path('/d/long.pdf'),
            name: 'long.pdf',
            size: 1001,
            mimeType: 'application/pdf',
          ),
        ]),
      files: [ConfirmBoxRig.doc('a.pdf')],
    );
    await rig.box.replace(rig.box.selection.items.single.id);
    await tester.pumpAndSettle();
    expect(rig.box.selection.items.single.facts.name, 'long.pdf');

    await tester.tap(find.byKey(const ValueKey('attach-send')));
    await tester.pumpAndSettle();
    expect(rig.outcome, isNull);
    expect(host.interactions, [
      const AttachInteraction.refused(AttachRefusal.fileTooLarge),
    ]);
  });

  for (final isTouch in [true, false]) {
    testWidgets("an item's buttons take the touches around them, "
        '${isTouch ? 'under a finger' : 'and with a mouse only their own'}', (
      tester,
    ) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [ConfirmBoxRig.photo('a.jpg')],
        wrap: (app) => ChromeInputClassScope(child: app),
      );
      final kind = isTouch ? PointerDeviceKind.touch : PointerDeviceKind.mouse;
      await tester.tapAt(Offset.zero, kind: kind);
      await tester.pumpAndSettle();
      final button = tester.getRect(
        find.byKey(const ValueKey('confirm-box-menu-file:/p/a.jpg')),
      );
      expect(button.size, const Size(24, 26));
      final beside = button.bottomLeft + const Offset(-19, 12);
      // The button shows the press that lands beside it.
      final press = await tester.startGesture(beside, kind: kind);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final ink = find.descendant(
        of: find.byKey(const ValueKey('confirm-box-menu-file:/p/a.jpg')),
        matching: find.byType(ChromeInk),
      );
      expect(ink, isTouch ? _paintsPress : isNot(_paintsPress));
      await press.up();
      await tester.pumpAndSettle();
      expect(
        find.text(ChromeStringsPresets.english.attach.replaceItem),
        isTouch ? findsOneWidget : findsNothing,
      );
      expect(rig.box.selection.length, 1);
    });
  }

  group('keys', () {
    testWidgets('Enter sends', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(rig.outcome, isA<AttachOutcome$Send>());
    });

    testWidgets('Escape cancels and returns the caption', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        caption: const content.RichText.plain('hi'),
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(
        rig.outcome,
        const AttachOutcome.cancelled(content.RichText.plain('hi')),
      );
    });

    testWidgets('Enter does nothing while an input method composes', (
      tester,
    ) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      rig.box.panel.caption.text.value = const TextEditingValue(
        text: 'ni',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(rig.outcome, isNull);
    });

    testWidgets('Ctrl+O adds from the file dialog', (tester) async {
      final intake = FakeFileIntake()
        ..enqueuePick([ConfirmBoxRig.doc('more.pdf')]);
      final rig = await ConfirmBoxRig.open(
        tester,
        intake: intake,
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(rig.box.selection.length, 2);
    });
  });

  group('adding', () {
    testWidgets('every route adds to the open box', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      await rig.box.paste(
        FakeClipboardReader([ConfirmBoxRig.photo('pasted.png')]),
      );
      await tester.pump();
      expect(rig.box.selection.length, 2);
      expect(rig.box.isOpen, isTrue);
    });

    testWidgets('the web skips an item already in the box', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        policy: const AttachSheetPolicy.web(),
        attachPolicy: const AttachPolicy.web(),
        files: [ConfirmBoxRig.photo('a.jpg')],
      );
      rig.box.addFiles([
        const IntakeFile(
          source: IntakeSource.blob('other handle'),
          name: 'a.jpg',
          size: 900,
          mimeType: 'image/jpeg',
        ),
      ]);
      expect(rig.box.selection.length, 1);
    });

    testWidgets('150 items are taken, and plan into 15 groups', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [for (var i = 0; i < 150; i++) ConfirmBoxRig.photo('$i.jpg')],
      );
      expect(rig.box.selection.length, 150);
      final plan = planSend(
        SendRequest(
          items: rig.box.selection.items,
          caption: content.RichText.empty,
        ),
        const AttachPolicy.desktop(),
        const AttachLimits(),
      );
      expect((plan as SendPlan$Ready).sends, hasLength(15));
    });
  });

  test('desktop and web families', () {
    expect(
      AttachSheetPolicy.forPlatform(TargetPlatform.macOS, isWeb: false),
      isA<AttachSheetPolicy$Desktop>(),
    );
    expect(
      AttachSheetPolicy.forPlatform(TargetPlatform.android, isWeb: true),
      isA<AttachSheetPolicy$Web>(),
    );
    final web = const AttachSheetPolicy.web().confirmBox!;
    expect(
      (web.width, web.radius, web.previewWidth, web.dimOpacity),
      (420.0, 40.0, 384.0, 0.3),
    );
    final desktop = const AttachSheetPolicy.desktop().confirmBox!;
    expect(
      (desktop.width, desktop.previewWidth, desktop.maxHeight),
      (364.0, 308.0, 1280.0),
    );
    expect(desktop.dismissesOnOutsideTap, isFalse);
  });

  testWidgets('Send waits for preparation, ten at a time', (tester) async {
    final started = <(String, PreparationIntent)>[];
    final pending = <Completer<PreparedMedia>>[];
    final preparation = AttachPreparation(
      prepare: (input, intent) {
        started.add((input.path, intent));
        final done = Completer<PreparedMedia>();
        pending.add(done);
        return done.future;
      },
    );
    final rig = await ConfirmBoxRig.open(
      tester,
      preparation: preparation,
      files: [for (var i = 0; i < 12; i++) ConfirmBoxRig.photo('$i.jpg')],
    );
    await tester.tap(find.byKey(const ValueKey('attach-send')));
    await tester.pump();
    expect(started, hasLength(10));
    expect(started.first.$2, isA<PreparationIntent$Photo>());
    expect(started.first.$1, '/p/0.jpg');
    expect(find.byKey(const ValueKey('confirm-box-preparing')), findsOneWidget);
    expect(rig.outcome, isNull);

    PreparedMedia out(int i) => PreparedMedia(
      kind: PreparedKind.photo,
      path: '/out/$i.jpg',
      isOriginal: false,
      byteSize: 100,
    );
    for (var i = 0; i < 12; i++) {
      while (pending.length <= i) {
        await tester.pump();
      }
      pending[i].complete(out(i));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final outcome = rig.outcome! as AttachOutcome$Send;
    expect(outcome.prepared, hasLength(12));
    expect(outcome.prepared.values.first.path, '/out/0.jpg');
  });

  testWidgets('Send waits for the photos and leaves an edited video to its '
      'job', (tester) async {
    final read = <String>[];
    final rig = await ConfirmBoxRig.open(
      tester,
      preparation: AttachPreparation(
        prepare: (input, _) async {
          read.add(input.path);
          return PreparedMedia(
            kind: PreparedKind.photo,
            path: '/out${input.path}',
            isOriginal: false,
            byteSize: 100,
          );
        },
      ),
      files: [
        ConfirmBoxRig.photo('0.jpg'),
        const IntakeFile(
          source: IntakeSource.path('/p/v.mp4'),
          name: 'v.mp4',
          size: 900,
          mimeType: 'video/mp4',
        ),
      ],
    );
    final [photo, video] = rig.box.selection.items.toList();
    rig.box.selection.update(
      video.id,
      (item) => item.copyWith(
        edits: ItemEdits(recipe: const [1]),
        derived: const DerivedOutput(byteSize: 10),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('attach-send')));
    await tester.pumpAndSettle();
    final outcome = rig.outcome! as AttachOutcome$Send;
    expect(read, ['/p/0.jpg']);
    expect(outcome.prepared.keys, [photo.id]);
    expect(outcome.request.items, hasLength(2));
  });

  group('editing', () {
    Future<(AttachEditDriver, AttachEditor, ConfirmBoxRig, _Refusals)> openWith(
      WidgetTester tester,
    ) async {
      final d = await AttachEditDriver.create(tester);
      final editor = d.editor();
      final host = _Refusals();
      final clock = PlaybackClock(ticks: ManualPlaybackTickSource());
      final scope = AssetCacheScope(
        producer: FakeAssetProducer(),
        clock: clock,
      );
      addTearDown(() {
        scope.dispose();
        clock.dispose();
      });
      final rig = await ConfirmBoxRig.open(
        tester,
        selection: d.selection,
        editor: editor,
        host: host,
        wrap: (app) => AssetCacheProvider(scope: scope, child: app),
        files: [
          IntakeFile(
            source: IntakeSource.path(d.picture),
            name: 'original.png',
            size: 900,
            mimeType: 'image/png',
          ),
          ConfirmBoxRig.doc('a.pdf'),
        ],
      );
      return (d, editor, rig, host);
    }

    Finder edit(AttachItem item) =>
        find.byKey(ValueKey('confirm-box-single-${item.id}'));

    testWidgets('a photo has the entry and a document has none; a burst opens '
        'one editor; what comes back is drawn and sent', (tester) async {
      final (d, editor, rig, _) = await openWith(tester);
      final photo = d.selection.items.first;
      expect(edit(d.selection.items.last), findsNothing);
      expect(find.byKey(const ValueKey('confirm-box-edited')), findsNothing);
      expectChromeText(tester);

      await tester.tap(edit(photo));
      await tester.tap(edit(photo), warnIfMissed: false);
      await d.editInRoute(editor);

      final edited = d.selection.items.first;
      expect(edited.isEdited, isTrue);
      expect(find.byKey(const ValueKey('confirm-box-edited')), findsOneWidget);
      expect(
        tester.widget<AssetView>(find.byType(AssetView)).content.encoded,
        edited.derived!.thumbnailKey,
      );

      rig.box.panel.send();
      await tester.pumpAndSettle();
      final sent = rig.outcome! as AttachOutcome$Send;
      expect(sent.request.items.first, edited);
    });

    testWidgets('a click on a picture of a group edits it, a drag moves it, '
        'and the edit goes with it', (tester) async {
      final (d, editor, rig, _) = await openWith(tester);
      rig.box
        ..remove(d.selection.items.last.id)
        ..addFiles([ConfirmBoxRig.photo('b.jpg')]);
      await tester.pumpAndSettle();
      final [first, second] = d.selection.items.toList();
      final thumb = find.byKey(ValueKey('confirm-box-thumb-${first.id}'));
      await tester.drag(
        thumb,
        const Offset(170, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(
        [for (final item in d.selection.items) item.id],
        [second.id, first.id],
      );
      expect(editor.isBusy, isFalse);

      await tester.tap(thumb, kind: PointerDeviceKind.mouse);
      await d.editInRoute(editor);
      expect(d.selection.items.last.id, first.id);
      expect(d.selection.items.last.isEdited, isTrue);
      expect(
        find.descendant(
          of: thumb,
          matching: find.byKey(const ValueKey('confirm-box-edited')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('as files there is no entry; the edit of a deleted photo goes '
        'with it', (tester) async {
      final (d, editor, rig, _) = await openWith(tester);
      final photo = d.selection.items.first;
      await tester.tap(edit(photo));
      await d.editInRoute(editor);
      expect(d.names, isNotEmpty);

      rig.box.panel.options.value = const SendOptions(asFiles: true);
      await tester.pumpAndSettle();
      expect(edit(photo), findsNothing);
      expect(rig.box.canEdit(photo), isFalse);

      rig.box.remove(photo.id);
      expect(editor.edited(photo).isEdited, isFalse);
      await d.until(() => d.names.isEmpty);
    });

    testWidgets('a photo whose file is gone is told over the box', (
      tester,
    ) async {
      final (d, _, _, host) = await openWith(tester);
      File(d.picture).deleteSync();
      await tester.tap(edit(d.selection.items.first));
      await d.until(() => host.interactions.isNotEmpty);
      expect(host.interactions, [const AttachInteraction.editNotOpened()]);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });
  });
}

final class _Refusals extends AttachSheetHost {
  final List<AttachInteraction> interactions = [];

  @override
  void interaction(AttachInteraction interaction) =>
      interactions.add(interaction);
}

/// A desktop whose edits keep the title.
base class _TitledDesktop extends AttachSheetPolicy$Desktop {
  const _TitledDesktop();

  @override
  ConfirmBoxStyle get confirmBox =>
      ConfirmBoxStyle.$Desktop.copyWith(edit: () => null);
}
