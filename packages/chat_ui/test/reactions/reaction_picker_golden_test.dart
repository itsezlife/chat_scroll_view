/// Goldens of the full reaction picker: every reaction with the packs, a
/// chat's list of twenty as one grid, and the strip of a message at its limit
/// of different reactions, which does not expand.
///
/// Drawn with the test font (every glyph a square): they check geometry and
/// the token colours. Regenerate with `scripts/goldens --update` (baselines
/// are the CI runner's).
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';

import 'reaction_support.dart';

void main() {
  useGoldenBaselines(
    'test/reactions/reaction_picker_golden_test.dart',
    tolerance: 0.01,
  );
  tearDown(ChatPreImeBackBinding.debugReset);

  for (final presentation in ChatMessageMenuPresentation.values)
    for (final flat in [false, true])
      testWidgets('${presentation.name}, ${flat ? 'a list' : 'all'}', (
        tester,
      ) async {
        await openReactionPicker(
          tester,
          presentation: presentation,
          flat: flat,
          onMessage: [
            ReactionCount(pickerReactions[2], count: 1, chosenOrder: 0),
          ],
          customAvailable: false,
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/reaction_picker_${presentation.name}_'
            '${flat ? 'list' : 'all'}.png',
          ),
        );
      });

  testWidgets('a message at its limit offers what it has', (tester) async {
    final strip = ReactionStripOrder.of(
      recents: const [],
      setOrder: pickerReactions,
      effective: MessageReactions([
        for (final reaction in pickerReactions.take(11))
          ReactionCount(reaction, count: 1),
      ]),
    );
    expect(strip.expands, isFalse);
    await tester.pumpWidget(
      reactionHost(
        width: 400,
        ChatMessageMenuReactions(
          reactions: strip.reactions,
          onReaction: (_, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(expandControl, findsNothing);
    await expectLater(
      find.byType(ChatMessageMenuReactions),
      matchesGoldenFile('goldens/reaction_strip_limit.png'),
    );
  });
}
