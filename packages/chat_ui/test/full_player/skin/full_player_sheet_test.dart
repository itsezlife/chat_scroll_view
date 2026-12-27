import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';

import '../full_player_rig.dart';
import 'full_player_skin_rig.dart';

void main() {
  final sheet = find.byType(FullPlayerSheet);
  final header = find.byKey(FullPlayerSheet.headerKey);
  final cover = find.byKey(FullPlayerSheet.coverKey);

  double shown(WidgetTester tester, Finder finder) => tester
      .widget<FadeTransition>(
        find.ancestor(of: finder, matching: find.byType(FadeTransition)).first,
      )
      .opacity
      .value;

  Future<void> scrollTo(FullPlayerSkinRig rig, double pixels) async {
    tester(rig).jumpTo(pixels);
    await rig.settle();
  }

  group('the sheet', () {
    testWidgets('has the chrome text and its list and controls', (
      tester,
    ) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester);
      expect(rig.didOpen, isTrue);
      expect(
        find.ancestor(of: sheet, matching: find.byType(ChromeSheetRoot)),
        findsOneWidget,
      );
      expectChromeText(tester, within: sheet);
      expect(rig.rowsBuilt, [4, 3, 2, 1, 0]);
      expect(
        tester.getRect(find.byType(FullPlayerControls)),
        const Rect.fromLTRB(0, 621, 360, 800),
      );
    });

    testWidgets('stands as high as its rows ask for', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester);
      // 24 + 56 + (776 - (179 + 11 + 5 * 56) + 8).
      expect(tester.getRect(rig.row(4)).top, 394);
      expect(rig.card.top, 370);
      expect(shown(tester, header), 0);
    });

    testWidgets('a burst opens one', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester, opens: false);
      for (var i = 0; i < 4; i++) {
        await tester.tap(
          find.byKey(FullPlayerSkinRig.openerKey),
          warnIfMissed: false,
        );
      }
      await rig.settle();
      expect(sheet, findsOneWidget);
    });

    testWidgets('a press above it closes it, one on it does not', (
      tester,
    ) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester);
      await tester.tapAt(const Offset(180, 388));
      await rig.settle();
      expect(sheet, findsOneWidget);
      await tester.tapAt(const Offset(180, 300));
      await rig.settle();
      expect(sheet, findsNothing);
      expect(rig.presenter.isOpen, isFalse);
      await rig.open();
      expect(sheet, findsOneWidget);
    });

    testWidgets('a pull down closes it', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester);
      await tester.dragFrom(const Offset(180, 500), const Offset(0, 260));
      await rig.settle();
      expect(sheet, findsNothing);
    });

    testWidgets('back closes it', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester);
      await tester.binding.handlePopRoute();
      await rig.settle();
      expect(sheet, findsNothing);
    });

    testWidgets('a burst on its back button leaves the page under it', (
      tester,
    ) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(count: 30),
        at: 29,
        opens: false,
      );
      const page = ValueKey('page');
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              PageRouteBuilder<void>(
                pageBuilder: (context, _, _) =>
                    const SizedBox.expand(key: page),
              ),
            ),
      );
      await rig.settle();
      rig.presenter.open(tester.element(find.byKey(page)));
      await rig.settle();
      await scrollTo(rig, 600);
      final back = tester.getCenter(find.bySemanticsLabel('Back'));
      for (var tap = 0; tap < 3; tap++) {
        await tester.tapAt(back);
      }
      await rig.settle();
      expect(sheet, findsNothing);
      expect(find.byKey(page), findsOneWidget);
    });

    testWidgets('it closes the keyboard and does not bring it back', (
      tester,
    ) async {
      final focus = FocusNode();
      final text = TextEditingController();
      addTearDown(focus.dispose);
      addTearDown(text.dispose);
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        opens: false,
        under: Positioned(
          top: 100,
          left: 0,
          width: 300,
          child: EditableText(
            controller: text,
            focusNode: focus,
            style: const TextStyle(),
            cursorColor: const Color(0xFF000000),
            backgroundCursorColor: const Color(0xFF000000),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
      await rig.open();
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.binding.handlePopRoute();
      await rig.settle();
      expect(sheet, findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('it goes with the music', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester);
      rig.rig.player.music.close();
      await tester.pump();
      // It leaves as it was.
      expect(find.byType(FullPlayerControls), findsOneWidget);
      await rig.settle();
      expect(sheet, findsNothing);
    });

    testWidgets('pulled up it has a bar in place of its corners', (
      tester,
    ) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(count: 30),
        at: 29,
      );
      await scrollTo(rig, 600);
      expect(rig.card.top, 0);
      expect(shown(tester, header), 1);
      expect(tester.getRect(header), const Rect.fromLTRB(0, 24, 360, 80));
      expect(find.text('Music'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await rig.settle();
      expect(sheet, findsNothing);
    });

    testWidgets('left between the two it goes on up', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(count: 30),
        at: 29,
      );
      final rest = tester.getRect(rig.row(29)).top - 80;
      final drag = await tester.startGesture(const Offset(180, 600));
      await drag.moveBy(const Offset(0, -20));
      await drag.moveBy(Offset(0, -(rest - 15)));
      await tester.pump(const Duration(milliseconds: 400));
      await drag.up();
      await rig.settle();
      expect(tester.getRect(rig.row(29)).top, 87);
      expect(rig.card.top, 0);
    });
  });

  group('the list', () {
    testWidgets('begins with the track that plays in view', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(count: 40),
        at: 5,
      );
      final row = tester.getRect(rig.row(5));
      expect(row.top, greaterThanOrEqualTo(80));
      expect(row.bottom, lessThanOrEqualTo(621));
    });

    testWidgets('a row plays its track, the one that plays pauses', (
      tester,
    ) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester);
      await tester.tap(rig.row(4));
      await tester.pump();
      expect(rig.rig.shown.item.key.id, '4');
      await tester.tap(rig.row(4));
      await tester.pump();
      expect(rig.rig.shown.phase, PlayerBarPhase.paused);
      for (var i = 0; i < 5; i++) {
        await tester.tap(rig.row(4));
      }
      await rig.settle();
      expect(rig.rig.shown.phase, PlayerBarPhase.playing);
      expect(rig.rig.shown.item.key.id, '4');
    });

    testWidgets('a row says its track', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester);
      expect(rig.wordsIn(rig.row(3)), containsAllInOrder(['Song 3', 'Owls']));
    });

    testWidgets('a row has a menu by its button and by a hold', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester);
      final more = find.descendant(
        of: rig.row(3),
        matching: find.byType(FullPlayerButton),
      );
      await tester.tap(more);
      await tester.tap(more, warnIfMissed: false);
      await rig.settle();
      expect(find.text('Show in chat'), findsOneWidget);
      await tester.tap(find.text('Show in chat'));
      await rig.settle();
      expect(rig.rig.asked, [(FullPlayerAction.showInChat, rig.rig.songs[3])]);
      await tester.longPress(rig.row(4));
      await rig.settle();
      await tester.tap(find.text('Share'));
      await rig.settle();
      expect(rig.rig.asked.last, (FullPlayerAction.share, rig.rig.songs[4]));
      expect(rig.rig.shown.item.key.id, '2');
    });

    testWidgets('one track has no list, a second brings it', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(count: 1),
        at: 0,
      );
      expect(rig.rowsBuilt, isEmpty);
      expect(rig.card.top, 621 - 24);
      rig.rig.source.put(FullPlayerRig.song(1));
      await rig.settle();
      expect(rig.rowsBuilt, [1, 0]);
      expect(rig.card.top, lessThan(621 - 24));
    });

    testWidgets('a list told of again while it comes in comes in its time', (
      tester,
    ) async {
      Future<double> topAfter({required bool isTold}) async {
        final rig = await FullPlayerSkinRig.pumpOpener(
          tester,
          rig: FullPlayerRig(count: 1),
          at: 0,
        );
        rig.rig.source.put(FullPlayerRig.song(1));
        await tester.pump();
        final told = rig.rig.told.length;
        for (var frame = 0; frame < 20; frame++) {
          if (isTold) {
            final gate = rig.rig.gates[FullPlayerAction.values.first]!;
            gate.value = !gate.value;
          }
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(rig.rig.told.length, isTold ? told + 20 : told);
        final top = rig.card.top;
        await tester.pumpWidget(const SizedBox());
        return top;
      }

      final alone = await topAfter(isTold: false);
      expect(await topAfter(isTold: true), closeTo(alone, .5));
    });

    testWidgets('it loads on as it is scrolled, keeping its place', (
      tester,
    ) async {
      final full = FullPlayerRig(
        count: 60,
        atHand: {for (var i = 30; i < 34; i++) FullPlayerRig.song(i).key},
      );
      final rig = await FullPlayerSkinRig.pumpOpener(tester, rig: full, at: 32);
      expect(rig.rig.shown.list!.rows.length, greaterThan(4));
      final before = tester.getRect(rig.row(32)).top;
      final more = rig.rig.shown.list!.rows.length;
      await scrollTo(rig, tester_(tester).pixels + 100);
      await rig.settle();
      expect(rig.rig.shown.list!.rows.length, greaterThanOrEqualTo(more));
      expect(tester.getRect(rig.row(32)).top, before - 100);
    });

    testWidgets('an end that failed asks to be tried again', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(count: 80),
        at: 60,
      );
      rig.rig.source.failNext = Exception('no network');
      final list = tester_(tester);
      for (
        var i = 0;
        i < 30 && find.text('Try again').evaluate().isEmpty;
        i++
      ) {
        list.jumpTo(list.maxScrollExtent);
        await tester.pump(const Duration(milliseconds: 50));
      }
      final rows = rig.rig.shown.list!.rows.length;
      await tester.tap(find.text('Try again'));
      await rig.settle();
      expect(rig.rig.shown.list!.rows.length, greaterThan(rows));
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('the reversed order turns it, and it follows the track', (
      tester,
    ) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(count: 40),
        at: 39,
      );
      rig.full.chooseOrder(PlaybackOrder.reversed);
      await rig.settle();
      expect(rig.rig.rows.first, lessThan(rig.rig.rows.last));
      final row = tester.getRect(rig.row(39));
      expect(row.bottom, lessThanOrEqualTo(621));
    });
  });

  group('the search', () {
    Future<FullPlayerSkinRig> searching(WidgetTester tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(count: 30),
        at: 29,
      );
      await scrollTo(rig, 600);
      await tester.tap(find.bySemanticsLabel('Search'));
      await rig.settle();
      return rig;
    }

    testWidgets('finds tracks and marks what matched', (tester) async {
      final rig = await searching(tester);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(find.byType(EditableText), 'song 12');
      await rig.settle();
      expect(rig.rowsBuilt, [12]);
      expect(tester.getRect(rig.row(12)).top, 88);
      final tokens = FullPlayerTokens.fromPalette(const ChromePalette.light());
      final marked = <String>[];
      tester
          .widget<RichText>(
            find
                .descendant(of: rig.row(12), matching: find.byType(RichText))
                .first,
          )
          .text
          .visitChildren((span) {
            if (span case TextSpan(
              :final text?,
              :final style?,
            ) when style.color == tokens.match) {
              marked.add(text);
            }
            return true;
          });
      expect(marked, ['Song 12']);
      expectChromeText(tester, within: sheet);
    });

    testWidgets('says when there is nothing', (tester) async {
      final rig = await searching(tester);
      await tester.enterText(find.byType(EditableText), 'zebra');
      await rig.settle();
      expect(rig.rowsBuilt, isEmpty);
      expect(find.text('No music found'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Clear'));
      await rig.settle();
      expect(rig.rowsBuilt, isNotEmpty);
    });

    testWidgets('back leaves it, then the sheet', (tester) async {
      final rig = await searching(tester);
      await tester.enterText(find.byType(EditableText), 'song 12');
      await rig.settle();
      await tester.binding.handlePopRoute();
      await rig.settle();
      expect(find.byType(EditableText), findsNothing);
      expect(rig.rig.shown.list!.query, '');
      expect(sheet, findsOneWidget);
      await tester.binding.handlePopRoute();
      await rig.settle();
      expect(sheet, findsNothing);
    });

    testWidgets('a sheet that closes takes its search along', (tester) async {
      final rig = await searching(tester);
      await tester.enterText(find.byType(EditableText), 'song 12');
      await rig.settle();
      rig.presenter.close();
      await rig.settle();
      expect(sheet, findsNothing);
      expect(rig.rig.shown.list!.query, '');
      expect(tester.testTextInput.isVisible, isFalse);
    });
  });

  group('the large picture', () {
    final slots = FullPlayerSlots(
      art: (context, item, facts, stock) => const SizedBox.expand(),
    );

    testWidgets('comes by a press and goes by one', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(policy: FullPlayerPolicy.ios),
        style: FullPlayerStyle.ios,
        slots: slots,
      );
      final small = FullPlayerSkinRig.part(FullPlayerPart.cover);
      await tester.tap(small);
      await tester.tap(small, warnIfMissed: false);
      await rig.settle();
      expect(cover, findsOneWidget);
      expect(tester.getSize(cover), const Size(328, 328));
      await tester.tapAt(const Offset(10, 60));
      await rig.settle();
      expect(cover, findsNothing);
      expect(sheet, findsOneWidget);
    });

    testWidgets('back closes it before the sheet', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(policy: FullPlayerPolicy.ios),
        style: FullPlayerStyle.ios,
        slots: slots,
      );
      await tester.tap(FullPlayerSkinRig.part(FullPlayerPart.cover));
      await rig.settle();
      await tester.binding.handlePopRoute();
      await rig.settle();
      expect(cover, findsNothing);
      expect(sheet, findsOneWidget);
    });
  });

  testWidgets('iOS: three rows and a half in a block, floating', (
    tester,
  ) async {
    final rig = await FullPlayerSkinRig.pumpOpener(
      tester,
      rig: FullPlayerRig(policy: FullPlayerPolicy.ios, count: 30),
      style: FullPlayerStyle.ios,
      at: 29,
      size: const Size(390, 844),
      padding: const EdgeInsets.only(top: 47),
    );
    // The list goes from 47 + 38 to 844 - 198 and shows 217 of rows; all of
    // it is drawn 6 off the edges.
    const scale = (390 - 12) / 390;
    double drawn(double y) => 422 + (y - 422) * scale + (422 * (1 - scale) - 6);
    expect(tester.getRect(rig.row(29)).top, closeTo(drawn(646 - 217), 0.01));
    expect(rig.card.left, closeTo(6, 0.01));
    expect(rig.card.bottom, closeTo(838, 0.01));
    expect(tester.getRect(rig.row(29)).left, closeTo(6 + 16 * scale, 0.01));
    expect(header, findsNothing);
    await scrollTo(rig, 400);
    expect(rig.card, const Rect.fromLTRB(0, 47, 390, 844));
  });

  group('a host replaces', () {
    testWidgets('the parts of the sheet', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        slots: FullPlayerSlots(
          row: (context, view, item, stock) => Text('row ${item.key.id}'),
          header: (context, view, stock) => const Text('my bar'),
          controls: (context, view, stock) =>
              const SizedBox(height: 90, child: Text('my controls')),
          below: (context, view) =>
              const SizedBox(height: 50, child: Text('to my page')),
        ),
      );
      expect(find.text('row 4'), findsOneWidget);
      expect(find.text('my bar'), findsOneWidget);
      expect(find.text('my controls'), findsOneWidget);
      expect(tester.getRect(find.text('to my page')).bottom, 800);
      expect(rig.didOpen, isTrue);
    });

    testWidgets('its colours, sizes and words', (tester) async {
      const palette = ChromePalette.light();
      const own = Color(0xFF123456);
      const android = FullPlayerStyle.android;
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        style: android.copyWith(
          row: android.row.copyWith(extent: 70),
          sheet: android.sheet.copyWith(headGap: 40),
        ),
        theme: ChromeThemeData.fromPalette(
          palette,
          fullPlayer: FullPlayerTokens.fromPalette(
            palette,
          ).copyWith(sheet: own),
        ),
        strings: ChromeStringsPresets.russian,
      );
      expect(tester.getSize(rig.row(4)).height, 70);
      expect(tester.getRect(rig.row(4)).top - rig.card.top, 40);
      final card = tester.widget<DecoratedBox>(
        find.byKey(FullPlayerSheet.cardKey),
      );
      expect((card.decoration as BoxDecoration).color, own);
      expect(find.text('Музыка'), findsOneWidget);
    });
  });

  group('the form', () {
    testWidgets('where there is none nothing opens', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(policy: FullPlayerPolicy.web),
        style: FullPlayerStyle.desktop,
        size: const Size(1200, 800),
      );
      expect(rig.didOpen, isFalse);
      expect(sheet, findsNothing);
      expect(find.byType(FullPlayerPanel), findsNothing);
    });

    testWidgets('nothing plays, nothing opens', (tester) async {
      final rig = await FullPlayerSkinRig.pumpOpener(tester, opens: false);
      rig.rig.player.music.close();
      await rig.settle();
      await rig.open();
      expect(rig.didOpen, isFalse);
    });
  });
}

ScrollPosition tester(FullPlayerSkinRig rig) => tester_(rig.tester);

ScrollPosition tester_(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;
