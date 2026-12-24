import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';
import 'unread_reactions_support.dart';

/// A chat of rows 200 tall, each with its chips at the bottom.
class _Chat extends StatelessWidget {
  const _Chat({
    required this.bench,
    required this.scroll,
    required this.reactions,
  });

  final UnreadReactionsBench bench;
  final ScrollController scroll;
  final ValueListenable<Map<int, MessageReactions>> reactions;

  @override
  Widget build(BuildContext context) => reactionHost(
    ReactionFlightOverlay(
      flight: bench.flight,
      personBuilder: personDisc,
      child: ValueListenableBuilder(
        valueListenable: reactions,
        builder: (context, reactions, _) => ListView.builder(
          controller: scroll,
          itemExtent: 200,
          itemCount: 40,
          itemBuilder: (context, index) => Align(
            alignment: Alignment.bottomLeft,
            child: UnreadReactionsSight(
              controller: bench.controller,
              message: 1000 + index,
              id: index,
              reactions: reactions[index] ?? MessageReactions.none,
              child: ReactionChips(
                reactions: reactions[index] ?? MessageReactions.none,
                set: reactionSet,
                kind: ChatKind.group,
                message: ReactionMessageKind.text,
                own: true,
                personBuilder: personDisc,
                flight: bench.flight,
                messageId: index,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  late UnreadReactionsBench bench;
  late ScrollController scroll;
  late ValueNotifier<Map<int, MessageReactions>> reactions;

  setUp(() {
    bench = UnreadReactionsBench()
      ..host.clip = const Rect.fromLTRB(0, 0, 800, 600);
    scroll = ScrollController();
    reactions = ValueNotifier({});
  });

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(UnreadReactionsController.confirmedFor);
    bench.dispose();
    scroll.dispose();
    reactions.dispose();
  }

  testWidgets(
    'scrolled into view, a row sends one read of its message and plays one '
    'effect; scrolled away and back it does no more',
    (tester) async {
      bench.server.value = 2;
      reactions.value = {
        10: unreadReactionsBy(const {101: heart}),
        30: unreadReactionsBy(const {101: heart}),
      };
      await tester.pumpWidget(
        _Chat(bench: bench, scroll: scroll, reactions: reactions),
      );
      scroll.jumpTo(1580);
      await tester.pump();
      expect(bench.host.reads, isEmpty, reason: 'its chips are under the edge');

      scroll.jumpTo(1800);
      await tester.pump();
      expect(bench.host.reads, [
        {1010},
      ]);
      expect(bench.controller.state.data.count, 1);
      expect(bench.effects, [(10, heart)]);

      await tester.pump(const Duration(seconds: 3));
      scroll.jumpTo(0);
      await tester.pump();
      scroll.jumpTo(1800);
      await tester.pump(const Duration(seconds: 1));
      expect(bench.host.reads, hasLength(1));
      expect(bench.effects, hasLength(1));
      await close(tester);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.macOS])
    testWidgets(
      'as time passes nothing is asked for the messages in view',
      (tester) async {
        bench.server.value = 1;
        reactions.value = {
          1: unreadReactionsBy(const {101: heart}),
          2: MessageReactions(const [ReactionCount(thumb, count: 3)]),
        };
        await tester.pumpWidget(
          _Chat(bench: bench, scroll: scroll, reactions: reactions),
        );
        await tester.pumpAndSettle();
        expect(bench.host.reads, hasLength(1));
        bench.host
          ..tell(1001, const {})
          ..pending = UnreadReactionsBench.nothing;
        bench.server.value = 0;
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(minutes: 1));
        }
        expect(bench.host.reads, hasLength(1));
        expect(bench.host.allReads, 0);
        expect(bench.host.gone, isEmpty);
        expect(bench.source.requests, isEmpty);
        expect(tester.binding.hasScheduledFrame, isFalse);
        await close(tester);
      },
      variant: TargetPlatformVariant.only(platform),
    );

  testWidgets(
    'a reaction that comes to a message in view is read, and its people '
    'are thrown out beside the effect',
    (tester) async {
      await tester.pumpWidget(
        _Chat(bench: bench, scroll: scroll, reactions: reactions),
      );
      bench.server.value = 1;
      reactions.value = {
        1: unreadReactionsBy(const {101: heart, 102: heart}),
      };
      await tester.pump();
      expect(bench.host.reads, [
        {1001},
      ]);
      int discs() => tester
          .widgetList(
            find.descendant(
              of: find.byType(Flow),
              matching: find.byKey(
                const ValueKey<ReactionChipPerson>(
                  ReactionChipPerson.member(UserId(101)),
                ),
              ),
            ),
          )
          .length;
      expect(discs(), 0);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 300));
      expect(discs(), 1);
      expect(bench.effects, [(1, heart)]);
      await tester.pump(const Duration(seconds: 3));
      expect(discs(), 0);
      await close(tester);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
