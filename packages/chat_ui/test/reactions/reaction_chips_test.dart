import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeReactionSet;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _thumb = Reaction.emoji('👍');
const _heart = Reaction.emoji('❤️');
const _fire = Reaction.emoji('🔥');
const _custom = Reaction.custom(ContentKey.document('7'));

final _set = FakeReactionSet(const [_thumb, _heart, _fire]);

Finder _chip(Reaction reaction) => find.byKey(ReactionChips.chipKey(reaction));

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
    ChatKind kind = ChatKind.group,
    ReactionChipPlace place = ReactionChipPlace.incoming,
    TextDirection direction = TextDirection.ltr,
    double width = 300,
    bool enabled = true,
  }) => tester.pumpWidget(
    MaterialApp(
      builder: (context, child) =>
          ChromeThemeScope(palette: const ChromePalette.light(), child: child!),
      home: Directionality(
        textDirection: direction,
        child: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: ReactionChips(
              reactions: MessageReactions(counts),
              set: _set,
              kind: kind,
              place: place,
              onPressed: enabled ? pressed.add : null,
              onLongPress: enabled
                  ? (reaction, chip) => held.add((reaction, chip))
                  : null,
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('a chip per reaction, the higher count first, with its count', (
    tester,
  ) async {
    await pump(tester, const [
      ReactionCount(_thumb, count: 1),
      ReactionCount(_heart, count: 12, chosenOrder: 0),
    ]);

    expect(tester.getSize(_chip(_thumb)), const Size(52, 26));
    expect(tester.getTopLeft(_chip(_heart)), Offset.zero);
    expect(
      tester.getTopLeft(_chip(_thumb)).dx,
      tester.getTopRight(_chip(_heart)).dx + 4,
    );
    expect(find.text('12'), findsOneWidget);
    expect(find.text('👍'), findsOneWidget);
    expectChromeText(tester);
  });

  testWidgets('a chip keeps its place when a tied one arrives before it', (
    tester,
  ) async {
    await pump(tester, const [ReactionCount(_thumb, count: 1)]);
    await pump(tester, const [
      ReactionCount(_heart, count: 1),
      ReactionCount(_thumb, count: 1),
    ]);

    expect(tester.getTopLeft(_chip(_thumb)), Offset.zero);
  });

  testWidgets("the user's own has the chosen colours of its place", (
    tester,
  ) async {
    for (final place in ReactionChipPlace.values) {
      await pump(tester, place: place, const [
        ReactionCount(_thumb, count: 1, chosenOrder: 0),
        ReactionCount(_heart, count: 1),
      ]);
      final colors = place.colorsOf(
        ReactionChipTokens.fromPalette(
          ChromeThemeScope.paletteOf(tester.element(_chip(_thumb))),
        ),
      );
      Color? fillOf(Reaction reaction) => switch (tester
          .widget<DecoratedBox>(
            find.descendant(
              of: _chip(reaction),
              matching: find.byType(DecoratedBox),
            ),
          )
          .decoration) {
        BoxDecoration(:final color) => color,
        _ => null,
      };

      expect(fillOf(_thumb), colors.chosenFill, reason: place.name);
      expect(fillOf(_heart), colors.fill, reason: place.name);
    }
  });

  testWidgets('chips past the width go on the next line, mirrored right to '
      'left; the geometry says where', (tester) async {
    const counts = [
      ReactionCount(_thumb, count: 3),
      ReactionCount(_heart, count: 2),
      ReactionCount(_fire, count: 1),
    ];
    for (final direction in TextDirection.values) {
      await pump(tester, counts, width: 120, direction: direction);

      final row = tester.getRect(find.byType(ReactionChips));
      final geometry = ReactionChipsGeometry.of(
        tester.element(find.byType(ReactionChips)),
        counts,
        maxWidth: 120,
      );
      expect(row.size, const Size(108, 56));
      expect(geometry.size, row.size);
      expect(geometry.chips, [
        for (final count in counts) tester.getRect(_chip(count.reaction)),
      ]);
      expect(tester.getTopLeft(_chip(_fire)), switch (direction) {
        TextDirection.ltr => const Offset(0, 30),
        TextDirection.rtl => const Offset(56, 30),
      });
    }
  });

  testWidgets('a press and a long press are reported, each once', (
    tester,
  ) async {
    await pump(tester, const [ReactionCount(_thumb, count: 1)]);

    await tester.tap(_chip(_thumb));
    expect(pressed, [_thumb]);

    await tester.longPress(_chip(_thumb));
    expect(held, [(_thumb, tester.getRect(_chip(_thumb)))]);
    expect(pressed, [_thumb]);
    await tester.pumpAndSettle();
  });

  testWidgets('every press of a burst is reported: the caller keeps the '
      'last', (tester) async {
    await pump(tester, const [ReactionCount(_thumb, count: 1)]);

    for (var i = 0; i < 5; i++) {
      await tester.tap(_chip(_thumb));
    }

    expect(pressed, hasLength(5));
    await tester.pumpAndSettle();
  });

  testWidgets('a chip is a button that says whether it is the user\'s', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const [
      ReactionCount(_thumb, count: 2, chosenOrder: 0),
      ReactionCount(_custom, count: 1),
    ]);

    expect(
      tester.getSemantics(_chip(_thumb)),
      matchesSemantics(
        label: '👍, 2',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
        hasLongPressAction: true,
      ),
    );
    expect(tester.getSemantics(_chip(_custom)).label, '1');
    handle.dispose();
  });

  testWidgets('no reactions take no room', (tester) async {
    await pump(tester, const []);

    expect(tester.getSize(find.byType(ReactionChips)), Size.zero);
  });
}
