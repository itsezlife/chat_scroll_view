import 'dart:ui' as ui;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';

final _desktop = TargetPlatformVariant.only(TargetPlatform.macOS);

void main() {
  late List<Reaction> pressed;
  late List<(Reaction, Rect)> held;

  setUp(() {
    pressed = [];
    held = [];
  });

  Future<void> pump(
    WidgetTester tester,
    List<ReactionCount> counts, {
    List<Reactor> recent = const [],
    ChatKind kind = ChatKind.channel,
    ReactionMessageKind message = ReactionMessageKind.text,
    bool own = false,
    TextDirection direction = TextDirection.ltr,
    double width = 300,
    bool enabled = true,
    Widget? time,
  }) => tester.pumpWidget(
    reactionHost(
      direction: direction,
      width: width,
      ReactionChips(
        reactions: MessageReactions(counts, recent: recent),
        set: reactionSet,
        kind: kind,
        message: message,
        own: own,
        personBuilder: personDisc,
        time: time,
        onPressed: enabled ? pressed.add : null,
        onLongPress: enabled
            ? (reaction, chip) => held.add((reaction, chip))
            : null,
      ),
    ),
  );

  testWidgets('a chip per reaction, the higher count first, with its count', (
    tester,
  ) async {
    await pump(tester, const [
      ReactionCount(thumb, count: 1),
      ReactionCount(heart, count: 12, chosenOrder: 0),
    ]);

    expect(tester.getSize(chip(thumb)), const Size(52, 26));
    // In a bubble it starts 2 before the text.
    expect(tester.getTopLeft(chip(heart)), const Offset(-2, 0));
    expect(
      tester.getTopLeft(chip(thumb)).dx,
      tester.getTopRight(chip(heart)).dx + 4,
    );
    expect(countOn(tester, heart).count, 12);
    expect(find.text('👍'), findsOneWidget);
    expectChromeText(tester);
  });

  testWidgets('a chip keeps its place when a tied one arrives before it', (
    tester,
  ) async {
    await pump(tester, const [ReactionCount(thumb, count: 1)]);
    await pump(tester, const [
      ReactionCount(heart, count: 1),
      ReactionCount(thumb, count: 1),
    ]);

    expect(tester.getTopLeft(chip(thumb)), const Offset(-2, 0));
  });

  for (final (variant, family) in [
    (TargetPlatformVariant.only(TargetPlatform.android), 'phone'),
    (_desktop, 'desktop'),
  ])
    testWidgets("the user's own has the chosen colours of its place, a "
        '$family', (tester) async {
      final tokens = switch (family) {
        'phone' => ReactionChipTokens.day.phone,
        _ => ReactionChipTokens.day.desktop,
      };
      for (final (message, own, colors) in [
        (ReactionMessageKind.text, false, tokens.incoming),
        (ReactionMessageKind.text, true, tokens.outgoing),
        (ReactionMessageKind.sticker, false, tokens.outsideIncoming),
        (ReactionMessageKind.sticker, true, tokens.outsideOutgoing),
      ]) {
        await pump(tester, message: message, own: own, const [
          ReactionCount(thumb, count: 1, chosenOrder: 0),
          ReactionCount(heart, count: 1),
        ]);
        await tester.pumpAndSettle();
        expect(chip(thumb), paints..rrect(color: colors.chosenFill));
        expect(chip(heart), paints..rrect(color: colors.fill));
        Color? countOf(Reaction reaction) => switch (family) {
          'phone' => countOn(tester, reaction).textStyle.color,
          _ =>
            tester
                .widget<Text>(
                  find.descendant(of: chip(reaction), matching: find.text('1')),
                )
                .style!
                .color,
        };
        expect(countOf(thumb), colors.chosenText);
        expect(countOf(heart), colors.text);
      }
    }, variant: variant);

  testWidgets('chips past the width go on the next line, mirrored right to '
      'left; the geometry says where', (tester) async {
    const counts = [
      ReactionCount(thumb, count: 3),
      ReactionCount(heart, count: 2),
      ReactionCount(fire, count: 1),
    ];
    for (final direction in TextDirection.values) {
      await pump(tester, counts, width: 120, direction: direction);

      final row = tester.getRect(find.byType(ReactionChips));
      final geometry = ReactionChipsGeometry.of(
        tester.element(find.byType(ReactionChips)),
        MessageReactions(counts),
        kind: ChatKind.channel,
        message: ReactionMessageKind.text,
        maxWidth: 120,
      );
      expect(row.size, const Size(106, 56));
      expect(geometry.size, row.size);
      expect(geometry.chips, [
        for (final count in counts) tester.getRect(chip(count.reaction)),
      ]);
      expect(tester.getTopLeft(chip(fire)), switch (direction) {
        TextDirection.ltr => const Offset(-2, 30),
        TextDirection.rtl => const Offset(56, 30),
      });
    }
  });

  for (final (variant, family, text) in [
    (TargetPlatformVariant.only(TargetPlatform.android), 'phone', '1.2K'),
    (_desktop, 'desktop', '12.3K'),
  ])
    testWidgets('right to left the picture leads, and the count reads left to '
        'right, a $family', (tester) async {
      for (final direction in TextDirection.values) {
        await pump(tester, direction: direction, const [
          ReactionCount(thumb, count: 1234, chosenOrder: 0),
          ReactionCount(heart, count: 12345),
        ]);
        await tester.pumpAndSettle();
        final shown = chip(family == 'phone' ? thumb : heart);
        final glyph = find.descendant(
          of: shown,
          matching: find.byType(ReactionPicture),
        );
        final middle = tester.getCenter(shown).dx;
        expect(
          tester.getCenter(glyph).dx,
          direction == TextDirection.ltr
              ? lessThan(middle)
              : greaterThan(middle),
        );
        final lefts = switch (family) {
          'phone' => _paintedLefts(tester, shown, text),
          _ => [
            for (var i = 0; i < text.length; i++)
              tester
                  .renderObject<RenderParagraph>(
                    find.descendant(of: shown, matching: find.text(text)),
                  )
                  .getBoxesForSelection(
                    TextSelection(baseOffset: i, extentOffset: i + 1),
                  )
                  .single
                  .left,
          ],
        };
        expect(lefts, hasLength(text.length), reason: '$direction');
        expect(lefts, [...lefts]..sort());
      }
    }, variant: variant);

  testWidgets('a press and a long press are reported, each once', (
    tester,
  ) async {
    await pump(tester, const [ReactionCount(thumb, count: 1)]);

    await tester.tap(chip(thumb));
    expect(pressed, [thumb]);

    await tester.longPress(chip(thumb));
    expect(held, [(thumb, tester.getRect(chip(thumb)))]);
    expect(pressed, [thumb]);
    await tester.pumpAndSettle();
  });

  testWidgets('every press of a burst is reported: the caller keeps the '
      'last', (tester) async {
    await pump(tester, const [ReactionCount(thumb, count: 1)]);

    for (var i = 0; i < 5; i++) {
      await tester.tap(chip(thumb));
    }

    expect(pressed, hasLength(5));
    await tester.pumpAndSettle();
  });

  testWidgets('a chip is a button that says whether it is the user\'s', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const [
      ReactionCount(thumb, count: 2, chosenOrder: 0),
      ReactionCount(custom, count: 1),
    ]);

    expect(
      tester.getSemantics(chip(thumb)),
      matchesSemantics(
        label: 'reaction 👍, 2, chosen by you',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
        hasLongPressAction: true,
      ),
    );
    expect(tester.getSemantics(chip(custom)).label, 'custom reaction, 1');
    handle.dispose();
  });

  testWidgets('no reactions take no room', (tester) async {
    await pump(tester, const []);

    expect(tester.getSize(find.byType(ReactionChips)), Size.zero);
  });

  testWidgets('a direct chat shows the two people, not a count', (
    tester,
  ) async {
    await pump(tester, kind: ChatKind.direct, const [
      ReactionCount(thumb, count: 2, chosenOrder: 0),
      ReactionCount(heart, count: 1),
    ]);

    Finder person(Reaction reaction, ReactionChipPerson who) => find.descendant(
      of: chip(reaction),
      matching: find.byKey(ValueKey(who)),
    );
    const me = ReactionChipPerson.me();
    const peer = ReactionChipPerson.peer();
    expect(countOn(tester, thumb).count, 0);
    expect(tester.getSize(chip(thumb)), const Size(71, 26));
    expect(tester.getTopLeft(person(thumb, me).first), const Offset(30, 3));
    expect(tester.getTopLeft(person(thumb, peer).first), const Offset(46, 3));
    expect(person(heart, me), findsNothing);
    expect(person(heart, peer), findsWidgets);
    expect(tester.getSemantics(chip(thumb)).label, contains(', 2'));
  });

  testWidgets('a time goes after the last chip, or under it', (tester) async {
    const time = SizedBox(key: ValueKey('time'), width: 40, height: 12);
    final placed = find.byKey(const ValueKey('time'));
    const counts = [ReactionCount(thumb, count: 1)];

    await pump(tester, counts, time: time);
    expect(tester.getTopLeft(placed), const Offset(60, 14));
    expect(tester.getSize(find.byType(ReactionChips)), const Size(100, 26));

    await pump(tester, counts, time: time, width: 99);
    expect(tester.getTopLeft(placed), const Offset(10, 28));
    expect(tester.getSize(find.byType(ReactionChips)), const Size(50, 40));
  });

  testWidgets('a desktop shortens from ten thousand, and shows the exact '
      'count under the mouse', (tester) async {
    await pump(tester, const [
      ReactionCount(thumb, count: 12345),
      ReactionCount(heart, count: 9999),
    ]);
    expect(find.text('12.3K'), findsOneWidget);
    expect(find.text('9999'), findsOneWidget);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(chip(heart)));
    await tester.pumpAndSettle();
    expect(find.byType(ChromeTooltip), findsNothing);

    await mouse.moveTo(tester.getCenter(chip(thumb)));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(ChromeTooltip),
        matching: find.text('12,345'),
      ),
      findsOneWidget,
    );
    expectChromeText(tester);
  }, variant: _desktop);

  testWidgets('under a text the row keeps its distance and the body stays '
      'mounted as chips come and go', (tester) async {
    Future<void> show(List<ReactionCount>? counts) => tester.pumpWidget(
      reactionHost(
        ReactionsBelow(
          message: ReactionMessageKind.text,
          body: const SizedBox(key: ValueKey('body'), width: 80, height: 20),
          chips: switch (counts) {
            final counts? => ReactionChips(
              reactions: MessageReactions(counts),
              set: reactionSet,
              kind: ChatKind.channel,
              message: ReactionMessageKind.text,
              own: false,
              personBuilder: personDisc,
            ),
            null => null,
          },
        ),
      ),
    );
    final below = find.byType(ReactionsBelow);

    await show(null);
    final body = tester.element(find.byKey(const ValueKey('body')));
    expect(tester.getSize(below), const Size(80, 20));

    await show(const [ReactionCount(thumb, count: 1)]);
    expect(tester.getTopLeft(chip(thumb)), const Offset(-2, 25));
    expect(tester.getSize(below), const Size(80, 51));

    await show(const []);
    await tester.pumpAndSettle();
    expect(tester.getSize(below), const Size(80, 20));
    expect(tester.element(find.byKey(const ValueKey('body'))), same(body));
  });
}

/// Where each character of [text] is in the rolling count of [chip], as it
/// paints it.
List<double> _paintedLefts(WidgetTester tester, Finder chip, String text) {
  final count = find.descendant(
    of: find.descendant(of: chip, matching: find.byType(ChromeCounterBadge)),
    matching: find.byType(CustomPaint),
  );
  final canvas = _ParagraphCanvas(text.length);
  tester
      .widget<CustomPaint>(count)
      .painter!
      .paint(canvas, tester.getSize(count));
  return canvas.lefts;
}

/// Reads the paragraphs drawn while they live.
class _ParagraphCanvas implements Canvas {
  _ParagraphCanvas(this.length);

  final int length;
  final List<double> lefts = [];

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) => lefts.addAll([
    for (var i = 0; i < length; i++)
      paragraph.getBoxesForRange(i, i + 1).single.left,
  ]);

  @override
  void noSuchMethod(Invocation invocation) {}
}
