/// Goldens of who reacted: the message menu's row, its page with and without
/// tabs, and the popup from a chip; left to right and right to left.
///
/// Drawn with the test font (every glyph a square) and plain discs for
/// people: they check geometry and the token colours. Regenerate with
/// `scripts/goldens --update` (baselines are the CI runner's).
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';

import 'reaction_support.dart';

MessageReactors _reactors(int thumbs, int hearts) {
  final all = [
    for (var i = 0; i < thumbs; i++) reactor(i + 1, thumb),
    for (var i = 0; i < hearts; i++) reactor(i + 101, heart),
  ];
  return MessageReactors(
    source: FakeReactorsSource({(const CachedChatId('c'), 1): all}),
    chat: const CachedChatId('c'),
    message: 1,
    reactions: MessageReactions(
      [
        ReactionCount(thumb, count: thumbs),
        ReactionCount(heart, count: hearts),
      ],
      recent: all.take(3).toList(),
      canSeeList: true,
    ),
    kind: ChatKind.group,
  );
}

void main() {
  useGoldenBaselines(
    'test/reactions/reactors_golden_test.dart',
    tolerance: 0.01,
  );

  for (final direction in TextDirection.values) {
    for (final (name, thumbs, hearts) in [('plain', 3, 1), ('tabs', 9, 1200)])
      testWidgets('the row and the page, $name, ${direction.name}', (
        tester,
      ) async {
        final lists = ReactorsLists(_reactors(thumbs, hearts));
        addTearDown(lists.dispose);
        await tester.pumpWidget(
          reactionHost(
            direction: direction,
            width: ReactorsMenuPage.width,
            RepaintBoundary(
              key: const ValueKey('golden'),
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ReactorsMenuRow(
                      reactors: lists.of,
                      people: reactorPeople,
                      onTap: () {},
                    ),
                    const SizedBox(height: 8),
                    ReactorsMenuPage(
                      lists: lists,
                      people: reactorPeople,
                      onBack: () {},
                      onOpenUser: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byKey(const ValueKey('golden')),
          matchesGoldenFile('goldens/reactors_${name}_${direction.name}.png'),
        );
      });

    testWidgets('the popup, ${direction.name}', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 480)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        reactionHost(
          direction: direction,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => ReactorsPopup.show(
                context,
                reactors: _reactors(4, 2),
                reaction: thumb,
                chip: const Rect.fromLTWH(120, 100, 54, 26),
                people: reactorPeople,
                onOpenUser: (_) {},
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/reactors_popup_${direction.name}.png'),
      );
    });
  }
}
