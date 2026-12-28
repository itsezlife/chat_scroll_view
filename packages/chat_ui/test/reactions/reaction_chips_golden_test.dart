/// Goldens of the chips as each family draws them: a direct chat, a group at
/// three and at four reactions, a channel, the user's own, outside a bubble,
/// a custom reaction, and a long row with the time on its last line; left to
/// right and right to left.
///
/// Drawn with the test font (every glyph a square) and plain discs for
/// people: they check geometry and the token colours. Regenerate with
/// `scripts/goldens --update` (baselines are the CI runner's).
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';

import 'reaction_support.dart';

const _mine = ReactionCount(thumb, count: 1, chosenOrder: 0);

typedef _Case = ({
  ChatKind kind,
  ReactionMessageKind message,
  bool own,
  List<ReactionCount> counts,
  List<Reactor> recent,
});

_Case _case(
  ChatKind kind,
  List<ReactionCount> counts, {
  ReactionMessageKind message = ReactionMessageKind.text,
  bool own = false,
  List<Reactor> recent = const [],
}) => (kind: kind, message: message, own: own, counts: counts, recent: recent);

final List<_Case> _cases = [
  _case(ChatKind.direct, const [
    ReactionCount(thumb, count: 2, chosenOrder: 0),
    ReactionCount(heart, count: 1),
  ]),
  _case(
    ChatKind.group,
    const [
      ReactionCount(thumb, count: 2),
      ReactionCount(heart, count: 1, chosenOrder: 0),
    ],
    recent: [
      reactor(2, thumb),
      reactor(9, thumb),
      reactor(1, heart, mine: true),
    ],
  ),
  _case(ChatKind.group, const [
    ReactionCount(thumb, count: 3),
    ReactionCount(heart, count: 1, chosenOrder: 0),
  ]),
  _case(ChatKind.channel, const [
    ReactionCount(thumb, count: 12345),
    ReactionCount(heart, count: 1250),
  ]),
  _case(ChatKind.channel, own: true, const [
    _mine,
    ReactionCount(heart, count: 1),
  ]),
  for (final own in [false, true])
    _case(
      ChatKind.channel,
      own: own,
      message: ReactionMessageKind.sticker,
      const [_mine, ReactionCount(heart, count: 1)],
    ),
  _case(ChatKind.channel, const [
    ReactionCount(custom, count: 4),
    ReactionCount(thumb, count: 1),
  ]),
  _case(ChatKind.channel, [
    for (final (index, emoji) in '👍,❤️,🔥,🥰,👏,😁,🤔'.split(',').indexed)
      ReactionCount(Reaction.emoji(emoji), count: 70 - index * 9),
  ]),
];

void main() {
  useGoldenBaselines(
    'test/reactions/reaction_chips_golden_test.dart',
    tolerance: 0.01,
  );

  for (final (platform, family) in [
    (TargetPlatform.android, 'phone'),
    (TargetPlatform.macOS, 'desktop'),
  ])
    for (final direction in TextDirection.values)
      testWidgets(
        'the chips of a $family, ${direction.name}',
        (tester) async {
          await tester.pumpWidget(
            reactionHost(
              direction: direction,
              width: 260,
              RepaintBoundary(
                key: const ValueKey('chips'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in _cases)
                      ColoredBox(
                        color: switch ((item.message, item.own)) {
                          (ReactionMessageKind.sticker, _) => const Color(
                            0xFF7BA883,
                          ),
                          (_, true) => const Color(0xFFEFFFDE),
                          _ => const Color(0xFFFFFFFF),
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: ReactionChips(
                            reactions: MessageReactions(
                              item.counts,
                              recent: item.recent,
                            ),
                            set: reactionSet,
                            kind: item.kind,
                            message: item.message,
                            own: item.own,
                            personBuilder: personDisc,
                            time: const SizedBox(
                              width: 40,
                              height: 12,
                              child: ColoredBox(color: Color(0x66000000)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
          await expectLater(
            find.byKey(const ValueKey('chips')),
            matchesGoldenFile(
              'goldens/reaction_chips_${family}_${direction.name}.png',
            ),
          );
        },
        variant: TargetPlatformVariant.only(platform),
      );
}
