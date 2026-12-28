/// What a page places at the sheet's bottom: its bottom slot over the
/// keyboard and the panel's place, and the tab bar hidden while it asks.
///
/// **Seams:** `AttachPageScope.bottomSlot` and `tabBarHidden` on the paged
/// sheet ([PagesRig]), read through the rects of the slot, the panel and
/// the keyboard, and the tab bar's glass.
library;

import 'dart:math' as math;

import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_caption_dock.dart';
import 'pages_rig.dart';

const _slot = ValueKey('slot');

void main() {
  const android = AttachSheetPolicy.android();
  const ios = AttachSheetPolicy.ios();

  // Two pages, their scopes by id.
  Future<(PagesRig, Map<String, AttachPageScope>)> open(
    WidgetTester tester, {
    AttachSheetPolicy policy = ios,
    AttachSheetHost host = const AttachSheetHost(),
    double safeBottom = 0,
  }) async {
    if (safeBottom > 0) {
      tester.view.padding = FakeViewPadding(bottom: safeBottom * 3);
      tester.view.viewPadding = FakeViewPadding(bottom: safeBottom * 3);
    }
    final scopes = <String, AttachPageScope>{};
    final rig = await PagesRig.open(
      tester,
      policy: policy,
      host: host,
      viewBottomPadding: safeBottom > 0,
      pages: [
        for (final id in ['gallery', 'files'])
          rowsPage(id, onScope: (s) => scopes[id] = s),
      ],
    );
    return (rig, scopes);
  }

  Widget slot({double height = 40}) => SizedBox(
    key: _slot,
    height: height,
    width: double.infinity,
    child: const Text('Search'),
  );

  Rect slotRect(WidgetTester tester) => tester.getRect(find.byKey(_slot));

  double tabsShown(WidgetTester tester) => tester
      .widget<GlassSurface>(find.byKey(const ValueKey('attach-tab-bar-glass')))
      .opacity;

  // The keyboard at [height], covering the safe area as the engine tells it.
  void keyboard(WidgetTester tester, double height) {
    final view = tester.view;
    view.viewInsets = FakeViewPadding(bottom: height * 3);
    view.padding = FakeViewPadding(
      bottom: math.max(0, view.viewPadding.bottom - height * 3),
    );
  }

  group('the bottom slot', () {
    for (final (name, host) in [
      ('without a dock', AttachSheetHost.new),
      ('with a caption dock', DockHost.new),
    ]) {
      testWidgets('$name, stands on the safe area and follows the keyboard '
          'up and down', (tester) async {
        final (_, scopes) = await open(tester, host: host(), safeBottom: 20);
        scopes['gallery']!
          ..tabBarHidden = true
          ..bottomSlot = slot();
        await tester.pumpAndSettle();
        expect(slotRect(tester).bottom, 780);
        expectChromeText(tester, within: find.byKey(_slot));

        for (final up in [10.0, 120.0, 300.0, 150.0, 0.0]) {
          keyboard(tester, up);
          await tester.pump();
          expect(
            slotRect(tester).bottom,
            up > 20 ? 800 - up : 780,
            reason: 'keyboard $up',
          );
        }
      });
    }

    testWidgets("rises with the panel's place under it and comes back down "
        'with it, never past either end', (tester) async {
      final (rig, scopes) = await open(tester);
      scopes['gallery']!
        ..tabBarHidden = true
        ..bottomSlot = slot();
      await tester.pumpAndSettle();
      expect(slotRect(tester).bottom, 800);

      Future<List<double>> frames() async {
        final bottoms = <double>[];
        do {
          await tester.pump(const Duration(milliseconds: 16));
          bottoms.add(slotRect(tester).bottom);
        } while (tester.binding.hasScheduledFrame);
        return bottoms;
      }

      rig.selection.toggle(AttachItems.photo('p'));
      final up = await frames();
      final panel = tester.getRect(find.byKey(const ValueKey('attach-panel')));
      expect(slotRect(tester).bottom, closeTo(panel.top, 0.01));
      expect(up, [...up]..sort((a, b) => b.compareTo(a)));
      expect(up.where((y) => y < 799 && y > panel.top + 1), isNotEmpty);

      rig.selection.clear();
      final down = await frames();
      expect(down, [...down]..sort());
      expect(slotRect(tester).bottom, 800);
    });

    testWidgets("the page's last row ends at the slot's top", (tester) async {
      final (_, scopes) = await open(tester);
      final scope = scopes['gallery']!
        ..tabBarHidden = true
        // Taller than the tab bar, whose room the page keeps while it is away.
        ..bottomSlot = slot(height: 90);
      keyboard(tester, 200);
      await tester.pumpAndSettle();
      scope.requestExpansion();
      await tester.pumpAndSettle();
      final position = scope.scrollController.position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const ValueKey('gallery-row-59'))).bottom,
        closeTo(slotRect(tester).top, 0.5),
      );
    });

    testWidgets('a field in it keeps its focus as the panel comes and goes, '
        'and the caption keeps its text as the slot goes', (tester) async {
      final (rig, scopes) = await open(tester);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final scope = scopes['gallery']!
        ..tabBarHidden = true
        ..bottomSlot = Material(
          key: _slot,
          child: TextField(focusNode: focus),
        );
      await tester.pumpAndSettle();
      focus.requestFocus();
      await tester.pump();

      rig.selection.toggle(AttachItems.photo('p'));
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);

      scope.panel.caption.focusNode.requestFocus();
      await tester.pump();
      scope.bottomSlot = null;
      await tester.pumpAndSettle();
      expect(find.byKey(_slot), findsNothing);
      expect(scope.panel.caption.focusNode.hasFocus, isTrue);
    });

    testWidgets("is the shown page's own", (tester) async {
      final (rig, scopes) = await open(tester);
      await rig.tapTab('files');
      await rig.tapTab('gallery');
      scopes['files']!.bottomSlot = slot();
      await tester.pumpAndSettle();
      expect(find.byKey(_slot), findsNothing);

      await rig.tapTab('files');
      expect(find.byKey(_slot), findsOneWidget);
      expect(find.byKey(const ValueKey('attach-panel')), findsNothing);
    });
  });

  group('the hidden tab bar', () {
    testWidgets('leaves on its hide motion and comes back', (tester) async {
      final (rig, scopes) = await open(tester);
      final scope = scopes['gallery']!;
      expect(tabsShown(tester), 1);

      scope.tabBarHidden = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tabsShown(tester), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(tabsShown(tester), 0);
      expect(rig.tab('files').hitTestable(), findsNothing);

      scope.tabBarHidden = false;
      await tester.pumpAndSettle();
      expect(tabsShown(tester), 1);
      expect(rig.tab('files').hitTestable(), findsOneWidget);
    });

    testWidgets('stays away while the selection holds it, and the other way '
        'round', (tester) async {
      final (rig, scopes) = await open(tester);
      final scope = scopes['gallery']!..tabBarHidden = true;
      rig.selection.toggle(AttachItems.photo('p'));
      await tester.pumpAndSettle();
      scope.tabBarHidden = false;
      await tester.pumpAndSettle();
      expect(tabsShown(tester), 0, reason: 'something is selected');

      scope.tabBarHidden = true;
      rig.selection.clear();
      await tester.pumpAndSettle();
      expect(tabsShown(tester), 0, reason: 'the page hides it');

      scope.tabBarHidden = false;
      await tester.pumpAndSettle();
      expect(tabsShown(tester), 1);
    });

    testWidgets('Android: the sheet leaving its top does not bring it back '
        'while the page hides it', (tester) async {
      final (_, scopes) = await open(tester, policy: android);
      final scope = scopes['gallery']!..requestExpansion();
      await tester.pumpAndSettle();
      scope.tabBarHidden = true;
      await tester.pumpAndSettle();
      final sheet = AttachSheetController.of(
        tester.element(find.byKey(const ValueKey('attach-page-area'))),
      );
      final collapse = sheet.collapse();
      await tester.pumpAndSettle();
      await collapse;
      expect(tabsShown(tester), 0);

      scope.tabBarHidden = false;
      await tester.pumpAndSettle();
      expect(tabsShown(tester), 1);
    });

    testWidgets('a burst of changes ends as the last one says', (tester) async {
      final (_, scopes) = await open(tester);
      final scope = scopes['gallery']!;
      for (var i = 0; i < 9; i++) {
        scope.tabBarHidden = i.isEven;
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(tabsShown(tester), 0);
    });

    testWidgets("is the shown page's own: another page keeps the tabs", (
      tester,
    ) async {
      final (rig, scopes) = await open(tester);
      await rig.tapTab('files');
      await rig.tapTab('gallery');
      scopes['files']!.tabBarHidden = true;
      await tester.pumpAndSettle();
      expect(tabsShown(tester), 1);

      await rig.tapTab('files');
      expect(tabsShown(tester), 0);
      scopes['files']!.tabBarHidden = false;
      await tester.pumpAndSettle();
      expect(tabsShown(tester), 1);
    });

    testWidgets('the bottom fade goes with it, and stays under a slot', (
      tester,
    ) async {
      final (_, scopes) = await open(tester);
      final fade = find.byKey(const ValueKey('attach-bottom-fade'));
      final scope = scopes['gallery']!..tabBarHidden = true;
      await tester.pumpAndSettle();
      expect(tester.getRect(fade).top, closeTo(800, 0.5));

      scope.bottomSlot = slot();
      await tester.pumpAndSettle();
      expect(tester.getRect(fade).bottom, closeTo(800, 0.5));
    });
  });
}
