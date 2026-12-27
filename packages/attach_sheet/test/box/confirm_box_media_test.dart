import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:attach_sheet/src/box/confirm_box_marks.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' as content;
import 'package:content_model/testing.dart' show FakeKeyValueStore;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_editor/testing.dart';

import 'confirm_box_driver.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _thumb(String name) => _key('confirm-box-thumb-file:/p/$name.jpg');

base class _Policy extends AttachSheetPolicy$Desktop {
  const _Policy(this.confirmBox);

  @override
  final ConfirmBoxStyle confirmBox;
}

/// The first of the pictures over the whole width, the rest in a row under it;
/// taller where the first is known to be tall.
ConfirmBoxGroup _layout(List<Size?> sizes, double width) {
  final first = switch (sizes.first) {
    final size? => width * size.height / size.width,
    null => 100.0,
  };
  final side = width / (sizes.length - 1);
  return ConfirmBoxGroup(
    places: [
      Rect.fromLTWH(0, 0, width, first),
      for (var i = 0; i < sizes.length - 1; i++)
        Rect.fromLTWH(i * side, first, side, 80),
    ],
    height: first + 80,
  );
}

void main() {
  final strings = ChromeStringsPresets.english.attach;

  Future<ConfirmBoxRig> open(
    WidgetTester tester, {
    AttachSheetPolicy policy = const AttachSheetPolicy.desktop(),
    String names = 'abc',
    ConfirmBoxGroupLayout? layout = _layout,
    ConfirmBoxSpoilerBuilder? spoiler,
    content.RichText caption = content.RichText.empty,
    Widget Function(Widget app)? wrap,
  }) => ConfirmBoxRig.open(
    tester,
    policy: policy,
    caption: caption,
    wrap: wrap,
    files: [
      for (final name in names.split('')) ConfirmBoxRig.photo('$name.jpg'),
    ],
    items: IntakeItems()..route(FakeFetcher()),
    slots: ConfirmBoxSlots(
      groupLayout: layout,
      thumbnail: (_, item) =>
          ColoredBox(key: ValueKey('drawn-${item.id}'), color: Colors.green),
      spoiler: spoiler,
    ),
  );

  // Without the particles, which never settle.
  Widget unmoving(Widget app) =>
      ChromeMotionScope(speed: ChromeMotionSpeed.instant, child: app);

  String orderOf(ConfirmBoxRig rig) =>
      rig.box.selection.items.map((item) => item.facts.name![0]).join();

  Future<TestGesture> grab(WidgetTester tester, String name) =>
      tester.startGesture(
        tester.getCenter(_thumb(name)),
        kind: PointerDeviceKind.mouse,
      );

  double pillOf(WidgetTester tester, String name) => tester
      .widget<Opacity>(
        find
            .ancestor(
              of: _key('confirm-box-menu-file:/p/$name.jpg'),
              matching: find.byType(Opacity),
            )
            .first,
      )
      .opacity;

  group('a picture moved by hand', () {
    testWidgets('all shrink, the buttons fade; the drop settles into its new '
        'place from under the pointer', (tester) async {
      final rig = await open(tester);
      final strip = tester.getRect(_key('confirm-box-strip'));
      final a = tester.getRect(_thumb('a'));
      final b = tester.getRect(_thumb('b'));

      final mouse = await grab(tester, 'c');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      expect(tester.getRect(_thumb('a')), a.deflate(2.5));
      expect(pillOf(tester, 'a'), 0.5);
      await tester.pump(const Duration(milliseconds: 75));
      expect(tester.getRect(_thumb('b')), b.deflate(5));
      expect(pillOf(tester, 'b'), 0);

      await mouse.moveTo(strip.topLeft + const Offset(100, 20));
      await tester.pump();
      final held = tester.getRect(_thumb('c'));
      expect(held.center, strip.topLeft + const Offset(100, 20));
      expect(orderOf(rig), 'abc');

      await mouse.up();
      await tester.pump();
      expect(orderOf(rig), 'cab');
      expect(tester.getRect(_thumb('c')).center, held.center);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.getRect(_thumb('c')).width,
        inExclusiveRange(held.width, a.width),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(_thumb('c')), a);
      expect(tester.getRect(_thumb('a')), b);
      expect(pillOf(tester, 'c'), 1);
      expectChromeText(tester);
    });

    testWidgets('caught again on its way, it goes on from there', (
      tester,
    ) async {
      final rig = await open(tester);
      final first = await grab(tester, 'c');
      await first.moveBy(const Offset(-60, -90));
      await tester.pump(const Duration(milliseconds: 200));
      await first.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(orderOf(rig), 'cab');
      final onItsWay = tester.getRect(_thumb('c'));
      final second = await grab(tester, 'c');
      await tester.pump();
      expect(tester.getRect(_thumb('c')), onItsWay);
      await second.moveBy(const Offset(40, 100));
      await second.up();
      await tester.pumpAndSettle();
      expect(orderOf(rig), 'acb');
    });

    testWidgets('it is over the others while it moves, and as it settles', (
      tester,
    ) async {
      await open(tester);
      List<Object?> painted() => [
        for (final cell in tester.widgetList<LayoutId>(find.byType(LayoutId)))
          if (cell.id case final String id when id.startsWith('file:')) id,
      ];
      final mouse = await grab(tester, 'a');
      await tester.pump();
      expect(painted().last, 'file:/p/a.jpg');
      await mouse.up();
      await tester.pump();
      expect(painted().last, 'file:/p/a.jpg');
      await tester.pumpAndSettle();
    });

    testWidgets('held at the edge of the list it scrolls on, and lands where '
        'it is let go', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        window: const Size(800, 500),
        files: [
          for (final name in 'abcdefgh'.split(''))
            ConfirmBoxRig.photo('$name.jpg'),
        ],
        slots: ConfirmBoxSlots(
          groupLayout: (sizes, width) => ConfirmBoxGroup(
            places: [
              for (var i = 0; i < sizes.length; i++)
                Rect.fromLTWH(0, i * 100, width, 100),
            ],
            height: sizes.length * 100,
          ),
          thumbnail: (_, _) => const ColoredBox(color: Colors.green),
        ),
      );
      final list = tester.getRect(_key('confirm-box-list'));
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(
              of: _key('confirm-box-list'),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(scroll.maxScrollExtent, greaterThan(300));
      Future<void> pump(int frames) async {
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      final mouse = await grab(tester, 'a');
      await pump(12);
      expect(scroll.pixels, 0, reason: 'at the top there is nowhere to go');
      await mouse.moveTo(Offset(list.center.dx, list.bottom - 60));
      await pump(12);
      expect(scroll.pixels, 0, reason: 'not at the edge');

      final edge = Offset(list.center.dx, list.bottom - 2);
      await mouse.moveTo(edge);
      await pump(12);
      final first = scroll.pixels;
      expect(first, greaterThan(20));
      expect(
        tester.getRect(_thumb('a')).center.dy,
        moreOrLessEquals(edge.dy, epsilon: 12),
        reason: 'it stays in the hand',
      );
      await pump(120);
      expect(scroll.pixels, scroll.maxScrollExtent);

      await mouse.moveTo(Offset(list.center.dx, list.top + 2));
      await pump(8);
      expect(scroll.pixels, lessThan(scroll.maxScrollExtent));
      await mouse.moveTo(list.center);
      await pump(4);
      final rest = scroll.pixels;
      await pump(8);
      expect(scroll.pixels, rest);
      await mouse.moveTo(edge);
      await pump(120);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(orderOf(rig), 'bcdefgha');
      expect(scroll.pixels, scroll.maxScrollExtent);
    });

    testWidgets('the wheel under a held picture leaves it in the hand', (
      tester,
    ) async {
      await ConfirmBoxRig.open(
        tester,
        window: const Size(800, 500),
        files: [
          for (final name in 'abcdefgh'.split(''))
            ConfirmBoxRig.photo('$name.jpg'),
        ],
        slots: ConfirmBoxSlots(
          groupLayout: (sizes, width) => ConfirmBoxGroup(
            places: [
              for (var i = 0; i < sizes.length; i++)
                Rect.fromLTWH(0, i * 100, width, 100),
            ],
            height: sizes.length * 100,
          ),
          thumbnail: (_, _) => const ColoredBox(color: Colors.green),
        ),
      );
      final list = tester.getRect(_key('confirm-box-list'));
      final mouse = await grab(tester, 'a');
      await mouse.moveTo(list.center);
      await tester.pump(const Duration(milliseconds: 200));
      final held = tester.getRect(_thumb('a')).center;
      final wheel = TestPointer(9, PointerDeviceKind.mouse)..hover(list.center);
      await tester.sendEventToBinding(wheel.scroll(const Offset(0, 120)));
      await tester.pump();
      expect(tester.getRect(_thumb('a')).center.dy, moreOrLessEquals(held.dy));
      await mouse.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a press on its buttons moves nothing; the menu opens', (
      tester,
    ) async {
      final rig = await open(tester);
      final menu = _key('confirm-box-menu-file:/p/b.jpg');
      final place = tester.getRect(_thumb('b'));
      final mouse = await tester.startGesture(
        tester.getCenter(menu),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getRect(_thumb('b')), place);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(find.text(strings.enableSpoiler), findsOneWidget);
      expect(orderOf(rig), 'abc');
    });

    testWidgets('a right click opens its menu', (tester) async {
      await open(tester);
      await tester.tap(
        _thumb('b'),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text(strings.replaceItem), findsOneWidget);
    });

    testWidgets('removed while it is held, the rest have their places', (
      tester,
    ) async {
      final rig = await open(tester);
      final mouse = await grab(tester, 'c');
      await mouse.moveBy(const Offset(-40, -40));
      await tester.pump(const Duration(milliseconds: 50));
      rig.box.remove(const AttachItemId('file:/p/c.jpg'));
      await tester.pumpAndSettle();
      await mouse.moveBy(const Offset(10, 0));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(orderOf(rig), 'ab');
      expect(pillOf(tester, 'a'), 1);
    });

    testWidgets('with less motion each step is there at once', (tester) async {
      final rig = await open(
        tester,
        wrap: (app) =>
            ChromeMotionScope(speed: ChromeMotionSpeed.instant, child: app),
      );
      final a = tester.getRect(_thumb('a'));
      final mouse = await grab(tester, 'c');
      await tester.pump();
      expect(tester.getRect(_thumb('a')), a.deflate(5));
      await mouse.moveBy(const Offset(-60, -100));
      await mouse.up();
      await tester.pump();
      expect(orderOf(rig), 'cab');
      expect(tester.getRect(_thumb('c')), a);
    });

    testWidgets('the order seen is the order sent; a caption, a spoiler and an '
        'edit stay with their picture', (tester) async {
      final rig = await open(
        tester,
        caption: const content.RichText.plain('all'),
        wrap: unmoving,
      );
      final selection = rig.box.selection;
      final [a, b, c] = selection.items.toList();
      final edits = ItemEdits(recipe: const [1]);
      selection
        ..update(b.id, (item) => item.copyWith(spoiler: true))
        ..update(c.id, (item) => item.copyWith(edits: edits));
      await tester.pumpAndSettle();
      final mouse = await grab(tester, 'c');
      await mouse.moveBy(const Offset(-60, -100));
      await mouse.up();
      await tester.pumpAndSettle();
      await tester.tap(_key('attach-send'));
      await tester.pumpAndSettle();
      final request = (rig.outcome! as AttachOutcome$Send).request;
      expect([for (final item in request.items) item.id], [c.id, a.id, b.id]);
      expect(request.items.first.edits, edits);
      expect(request.items.last.spoiler, isTrue);
      expect(request.caption.plain, 'all');
    });
  });

  testWidgets('a kept draft has the order after a reorder, the spoiler and the '
      'edit with their pictures', (tester) async {
    final edits = FakeEditFiles();
    final still = RecipeAssetId('edit-c.jpg');
    edits.files[still] = Uint8List(1);
    final recipe = EditRecipe(
      source: const RecipeSource(MediaDimensions(80, 60)),
    );
    final edited = AttachEditResults.itemResultOf(
      EditResult(
        recipe: recipe,
        encoded: Uint8List.fromList(
          const EditRecipeBytesCodec().encode(recipe),
        ),
        settings: const ExportSettings(),
        stillFile: still,
      ),
    );
    final files = AttachEditFiles(edits);
    final storage = FakeKeyValueStore();
    AttachDraftSession session() => AttachDraftSession(
      store: AttachDraftStore(storage, files: files.drafts),
      files: files,
      chatKey: 'c1',
    );
    final rig = await open(tester, wrap: unmoving);
    final selection = rig.box.selection;
    session().follow(selection);
    final [a, b, c] = selection.items.toList();
    selection
      ..update(b.id, (item) => item.copyWith(spoiler: true))
      ..update(
        c.id,
        (item) => item.copyWith(edits: edited.edits, derived: edited.derived),
      );
    await tester.pumpAndSettle();

    final mouse = await grab(tester, 'c');
    await mouse.moveBy(const Offset(-60, -100));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(orderOf(rig), 'cab');

    final kept = (await session().read())!.items.toList();
    expect([for (final item in kept) item.id], [c.id, a.id, b.id]);
    expect([for (final item in kept) item.isEdited], [true, false, false]);
    expect([for (final item in kept) item.spoiler], [false, false, true]);
  });

  // A read picture is one more fact, not a move; pictures would cross.
  testWidgets('a group takes the ratio of a picture as it is read at once', (
    tester,
  ) async {
    final rig = await open(tester);
    double height() => tester.getSize(_key('confirm-box-strip')).height;
    expect(height(), 180);
    final a = rig.box.selection.items.first;
    rig.box.pictures.learn(rig.box.pictures.of(a)!.key, const Size(100, 100));
    await tester.pump();
    expect(height(), 388);
    expect(tester.getSize(_thumb('a')).height, 308);
  });

  testWidgets('a picture on its own takes its ratio as it is read at once', (
    tester,
  ) async {
    final rig = await open(tester, names: 'a');
    final a = rig.box.selection.items.single;
    double height() =>
        tester.getSize(_key('confirm-box-single-${a.id}')).height;
    expect(height(), 245);
    rig.box.pictures.learn(rig.box.pictures.of(a)!.key, const Size(308, 145));
    await tester.pump();
    expect(height(), 145);
  });

  testWidgets('a picture that was read settles to another ratio, as an edit '
      'gives it', (tester) async {
    AttachItem sized(AttachItem item, int height) => AttachItem(
      id: item.id,
      source: item.source,
      kind: item.kind,
      facts: AttachFacts(
        name: item.facts.name,
        dimensions: AttachDimensions(308, height),
      ),
    );
    for (final (names, key, before, after) in [
      ('abc', 'confirm-box-strip', 180.0, 280.0),
      ('a', 'confirm-box-single-file:/p/a.jpg', 100.0, 200.0),
    ]) {
      final rig = await open(tester, names: names);
      final id = rig.box.selection.items.first.id;
      double height() => tester.getSize(_key(key)).height;
      rig.box.selection.update(id, (item) => sized(item, 100));
      await tester.pumpAndSettle();
      expect(height(), before);
      rig.box.selection.update(id, (item) => sized(item, 200));
      await tester.pump();
      expect(height(), before);
      await tester.pump(const Duration(milliseconds: 100));
      expect(height(), moreOrLessEquals((before + after) / 2));
      await tester.pumpAndSettle();
      expect(height(), after);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the corners of the group are round, those inside it square', (
    tester,
  ) async {
    await open(tester);
    BorderRadius cornersOf(String name) =>
        tester
                .widget<ClipRRect>(
                  find
                      .ancestor(
                        of: _thumb(name),
                        matching: find.byType(ClipRRect),
                      )
                      .first,
                )
                .borderRadius
            as BorderRadius;
    const round = Radius.circular(6);
    expect(
      cornersOf('a'),
      const BorderRadius.only(topLeft: round, topRight: round),
    );
    expect(cornersOf('b'), const BorderRadius.only(bottomLeft: round));
    expect(cornersOf('c'), const BorderRadius.only(bottomRight: round));
  });

  group('what a picture says of itself', () {
    // Read by the marks and seen on the picture.
    AttachItem with_(
      AttachItem item, {
      AttachKind? kind,
      AttachDimensions? size,
      Duration? length,
      bool spoiler = false,
      AttachTimer? timer,
      List<int>? settings,
    }) => item.copyWith(
      kind: kind,
      facts: AttachFacts(
        name: item.facts.name,
        dimensions: size,
        duration: length,
      ),
      spoiler: spoiler,
      timer: timer,
      edits: settings == null
          ? null
          : ItemEdits(recipe: const [1], settings: settings),
      derived: settings == null ? null : const DerivedOutput(byteSize: 1),
    );

    const large = AttachDimensions(2000, 1000);
    const minute = Duration(minutes: 1, seconds: 5);
    final cases =
        <
          (
            String,
            AttachItem Function(AttachItem),
            bool,
            ConfirmBoxMarks,
            List<String>,
          )
        >[
          (
            'a photo',
            (item) => with_(item, size: large),
            false,
            const ConfirmBoxMarks(),
            [],
          ),
          (
            'a large photo in high quality',
            (item) => with_(item, size: large),
            true,
            const ConfirmBoxMarks(isHd: true),
            ['hd'],
          ),
          (
            'a small one in high quality',
            (item) => with_(item, size: const AttachDimensions(1280, 1000)),
            true,
            const ConfirmBoxMarks(),
            [],
          ),
          (
            'a video',
            (item) => with_(item, kind: AttachKind.video, length: minute),
            true,
            const ConfirmBoxMarks(hasPlay: true, length: minute),
            ['play', 'length'],
          ),
          (
            'a video under a spoiler',
            (item) => with_(item, kind: AttachKind.video, spoiler: true),
            false,
            const ConfirmBoxMarks(),
            ['cover'],
          ),
          (
            'a video with a chosen quality',
            (item) => with_(
              item,
              kind: AttachKind.video,
              size: const AttachDimensions(1280, 720),
              settings: _quality,
            ),
            false,
            const ConfirmBoxMarks(hasPlay: true, quality: '720p'),
            ['play', 'quality'],
          ),
          (
            'a GIF',
            (item) => with_(item, kind: AttachKind.animation, length: minute),
            false,
            const ConfirmBoxMarks(isGif: true),
            ['gif'],
          ),
          (
            'gone after five seconds',
            (item) => with_(
              item,
              timer: const AttachTimer.after(Duration(seconds: 5)),
            ),
            false,
            const ConfirmBoxMarks(timer: '5'),
            ['timer'],
          ),
          (
            'gone after one view',
            (item) => with_(item, timer: const AttachTimer.once()),
            false,
            const ConfirmBoxMarks(timer: '1'),
            ['timer'],
          ),
        ];
    for (final (name, change, isHigh, marks, seen) in cases) {
      for (final names in ['a', 'ab']) {
        testWidgets('$name, of ${names.length}', (tester) async {
          final rig = await open(tester, names: names, wrap: unmoving);
          rig.box.panel.options.value = SendOptions(highQuality: isHigh);
          final id = rig.box.selection.items.first.id;
          rig.box.selection.update(id, change);
          await tester.pumpAndSettle();
          expect(
            ConfirmBoxMarks.of(rig.box, rig.box.selection.items.first),
            marks,
          );
          for (final mark in [
            'play',
            'length',
            'gif',
            'hd',
            'quality',
            'timer',
            'cover',
          ]) {
            expect(
              _key('confirm-box-$mark-$id'),
              seen.contains(mark) ? findsOneWidget : findsNothing,
              reason: mark,
            );
          }
          expectChromeText(tester);
        });
      }
    }

    testWidgets('a small picture says no more than it has room for', (
      tester,
    ) async {
      final rig = await open(
        tester,
        names: 'abcdefgh',
        layout: ConfirmBoxGroup.squares,
        policy: _Policy(ConfirmBoxStyle.$Desktop.copyWith(previewWidth: 160)),
      );
      final id = rig.box.selection.items.first.id;
      rig.box.selection.update(
        id,
        (item) => with_(item, kind: AttachKind.video, length: minute),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(_thumb('a')).width, lessThan(44));
      expect(_key('confirm-box-play-$id'), findsNothing);
      expect(_key('confirm-box-length-$id'), findsNothing);
    });

    testWidgets('a hidden picture is blurred once, moves by the clock of the '
        'box, and is not blurred again as a drag shrinks it', (tester) async {
      final rig = await open(tester);
      for (final item in rig.box.selection.items.toList()) {
        rig.box.selection.update(item.id, (i) => i.copyWith(spoiler: true));
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final veils = find.byType(MediaSpoilerVeil);
      expect(veils, findsNWidgets(3));
      expect(
        tester.widget<MediaSpoilerVeil>(veils.first).look,
        rig.box.style.spoiler,
      );
      var made = 0;
      ui.Image.onCreate = (_) => made++;
      addTearDown(() => ui.Image.onCreate = null);
      final mouse = await grab(tester, 'a');
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(made, 0);
      await mouse.up();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpWidget(const SizedBox());
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('a cover of the host stands in for it, and goes as the '
        'picture is lifted', (tester) async {
      final rig = await open(
        tester,
        spoiler: (_, item, _) => SizedBox(key: ValueKey('dust-${item.id}')),
      );
      final id = rig.box.selection.items.first.id;
      rig.box.selection.update(id, (item) => item.copyWith(spoiler: true));
      await tester.pumpAndSettle();
      expect(_key('dust-$id'), findsOneWidget);
      double cover() => tester
          .widget<Opacity>(
            find
                .ancestor(of: _key('dust-$id'), matching: find.byType(Opacity))
                .first,
          )
          .opacity;
      expect(cover(), 1);
      final mouse = await grab(tester, 'a');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(cover(), 0);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(cover(), 1);
    });
  });

  testWidgets('the web keeps its strip: nothing moves, nothing is said but '
      'that a picture is hidden', (tester) async {
    final rig = await open(
      tester,
      policy: const AttachSheetPolicy.web(),
      layout: null,
      wrap: unmoving,
    );
    final id = rig.box.selection.items.first.id;
    rig.box.selection.update(
      id,
      (item) => item.copyWith(kind: AttachKind.video, spoiler: true),
    );
    await tester.pumpAndSettle();
    final place = tester.getRect(_thumb('b'));
    // Five a row or fewer, 2 apart over 384.
    expect(place.width, moreOrLessEquals((384 - 4) / 3));
    final mouse = await grab(tester, 'b');
    await mouse.moveBy(const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.getRect(_thumb('b')), place);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(orderOf(rig), 'abc');
    expect(_key('confirm-box-play-$id'), findsNothing);
    expect(_key('confirm-box-cover-$id'), findsOneWidget);
  });

  group('the words of the footer', () {
    Future<void> openIn(
      WidgetTester tester, {
      required ChromeStrings words,
      required double scale,
      double window = 1200,
    }) async {
      await ConfirmBoxRig.open(
        tester,
        window: Size(window, 900),
        files: [ConfirmBoxRig.photo('a.jpg')],
        wrap: (app) => ChromeStringsScope(
          strings: words,
          child: MediaQuery(
            data: MediaQueryData(
              size: Size(window, 900),
              textScaler: TextScaler.linear(scale),
            ),
            child: app,
          ),
        ),
      );
    }

    bool isCut(WidgetTester tester, String key) {
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: _key(key), matching: find.byType(RichText)),
      );
      return text.didExceedMaxLines ||
          text.getMaxIntrinsicWidth(double.infinity) > text.size.width + 0.5;
    }

    const keys = ['confirm-box-add', 'confirm-box-cancel', 'attach-send'];
    // The test face is a full em wide a letter: about twice as wide as a real
    // one, so a scale of 0.5 is about the text at its size.
    for (final (name, words, scale, isWhole) in [
      ('English', ChromeStringsPresets.english, 0.5, true),
      ('Russian', ChromeStringsPresets.russian, 0.5, true),
      (
        'Russian, the text a third larger',
        ChromeStringsPresets.russian,
        0.67,
        true,
      ),
      (
        'Russian, the text three times as large',
        ChromeStringsPresets.russian,
        1.5,
        false,
      ),
    ]) {
      testWidgets('$name: ${isWhole ? 'whole' : 'the longest are cut'}', (
        tester,
      ) async {
        await openIn(tester, words: words, scale: scale);
        expect(keys.where((key) => isCut(tester, key)).isEmpty, isWhole);
        final box = tester.getRect(_key('confirm-box'));
        final rects = [for (final key in keys) tester.getRect(_key(key))];
        expect(rects.first.left - box.left, moreOrLessEquals(10));
        expect(box.right - rects.last.right, moreOrLessEquals(10));
        expect(rects[0].right, lessThanOrEqualTo(rects[1].left));
        expect(rects[1].right, lessThan(rects[2].left));
        expect(tester.takeException(), isNull);
      });
    }
  });
}

/// The settings of a video at its 1280 step, as an editor's result has them.
final List<int> _quality = utf8.encode(
  jsonEncode(
    const ExportSettingsCodec().encode(
      const ExportSettings(videoStep: CompressionPreset.side1280),
    ),
  ),
);
