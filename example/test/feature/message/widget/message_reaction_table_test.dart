/// What a press on a reaction does, by the family of the platform: the rows
/// of the behaviour table a chat's screen joins from its parts.
///
/// **Seam:** `ReactionChatRig`: a row of a mounted `ChatScrollView` under the
/// app's surfaces, over the fake server; observed through the widget tree,
/// the flight's runs and the action log.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_reaction_set.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_shell/panel_shell.dart';

import '../../../support/reaction_chat_rig.dart';

final List<Reaction> _set = const DemoReactionSet().order;

void main() {
  List<Reaction> ownOn(ReactionChatRig rig) =>
      rig.chat.reactions.effectiveAt(0).own;

  for (final (family, platform) in [
    ('a phone', TargetPlatform.android),
    ('a desktop', TargetPlatform.macOS),
  ])
    group(family, () {
      final variant = TargetPlatformVariant.only(platform);

      testWidgets('a press on a chip adds, the effect in place; the next '
          'takes it off and plays nothing', (tester) async {
        final rig = await ReactionChatRig.open(tester, reactions: [_set[4]]);
        await tester.tap(rig.chip(_set[4]));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(ownOn(rig), [_set[4]]);
        expect(rig.flight.runs.value.single.origin, isNull);
        expect(rig.flight.runs.value.single.effect, isNotNull);
        await rig.heard();
        await tester.pumpAndSettle();

        await tester.tap(rig.chip(_set[4]));
        await tester.pump();
        expect(ownOn(rig), isEmpty);
        expect(rig.flight.runs.value, isEmpty);
        await rig.heard();
        await tester.pumpAndSettle();
        expect(rig.server.reactionsOf(ReactionChatRig.chatId, 0)!.own, isEmpty);
        expect(rig.chip(_set[4]), findsOneWidget);
      }, variant: variant);

      testWidgets('a denied press on a chip is told on the chat', (
        tester,
      ) async {
        final rig = await ReactionChatRig.open(
          tester,
          rights: const ReactionCapabilities(
            reactionsMode: ReactionsMode.none(),
          ),
          reactions: [_set[4]],
        );
        await tester.tap(rig.chip(_set[4]));
        await tester.pump(const Duration(milliseconds: 400));
        expect(rig.toldOnChat(ReactionDenial.off), findsOneWidget);
        expect(rig.flight.runs.value, isEmpty);
        expect(rig.pending, isEmpty);
        await tester.pump(const Duration(seconds: 10));
      }, variant: variant);

      testWidgets('a choice in the strip closes the menu and flies from its '
          'slot', (tester) async {
        final rig = await ReactionChatRig.open(tester);
        await rig.openMenu();
        final from = tester.getCenter(rig.slot(_set[1]));
        await tester.tap(rig.slot(_set[1]));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final run = rig.flight.runs.value.single;
        expect(run.reaction, _set[1]);
        expect(run.origin!.center, within(distance: 2, from: from));
        await tester.pumpAndSettle();
        expect(rig.strip, isEmpty);
        await rig.heard();
        await tester.pumpAndSettle();
        expect(rig.chip(_set[1]), findsOneWidget);
      }, variant: variant);

      testWidgets("the user's own, chosen in the strip or the picker, comes "
          'off: nothing flies and the menu closes', (tester) async {
        final rig = await ReactionChatRig.open(tester);
        for (final fromPicker in [false, true]) {
          rig.chat.reactions.react(0, _set.first, ReactionTrigger.pick);
          await tester.pump();
          await rig.heard();
          await tester.pumpAndSettle();
          expect(rig.chip(_set.first), findsOneWidget);

          await rig.openMenu();
          if (fromPicker) {
            await rig.openPicker();
            await tester.tapAt(
              tester.getBottomLeft(find.byType(PanelSearchField)) +
                  const Offset(23, 18),
            );
          } else {
            await tester.tap(rig.slot(_set.first));
          }
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          expect(rig.flight.runs.value, isEmpty, reason: '$fromPicker');
          expect(ownOn(rig), isEmpty, reason: '$fromPicker');
          await tester.pumpAndSettle();
          expect(rig.strip, isEmpty);
          expect(find.byType(ReactionPicker), findsNothing);
          await rig.heard();
          await tester.pumpAndSettle();
          expect(rig.chip(_set.first), findsNothing);
        }
      }, variant: variant);

      testWidgets("a double press: the platform's default, then what the user "
          'chose', (tester) async {
        final rig = await ReactionChatRig.open(tester);
        await rig.pressTwice();
        final reacts = platform == TargetPlatform.android;
        expect(rig.replied, reacts ? isEmpty : [0]);
        expect(ownOn(rig), reacts ? [_set.first] : isEmpty);
        await rig.heard();
        await tester.pump(const Duration(seconds: 3));

        await rig.setting.setAction(
          reacts ? DoublePressAction.reply : DoublePressAction.react,
        );
        await rig.pressTwice();
        expect(rig.replied, [0]);
        expect(ownOn(rig), [_set.first]);
        if (!reacts) expect(rig.flight.runs.value.single.origin, isNull);
        expect(rig.tapped, isEmpty);
        await rig.heard();
        await tester.pumpAndSettle();
      }, variant: variant);

      for (final (name, rights, reactions) in [
        (
          'not allowed here',
          ReactionCapabilities(reactionsMode: ReactionsMode.list([_set[7]])),
          const <Reaction>[],
        ),
        (
          'off',
          const ReactionCapabilities(reactionsMode: ReactionsMode.none()),
          const <Reaction>[],
        ),
        (
          'with no right to react',
          const ReactionCapabilities(
            canReact: Capability.denied(DenialReason.everyone()),
          ),
          const <Reaction>[],
        ),
        (
          'new at the distinct limit',
          const ReactionCapabilities(distinctReactionsMax: 2),
          [_set[7], _set[5]],
        ),
      ])
        testWidgets('a double press with the quick reaction $name does '
            'nothing and says nothing', (tester) async {
          final rig = await ReactionChatRig.open(
            tester,
            rights: rights,
            reactions: reactions,
          );
          await rig.setting.setAction(DoublePressAction.react);
          await rig.setting.setReaction(_set.first);
          await rig.pressTwice();
          await tester.pump(const Duration(milliseconds: 400));
          expect(
            rig.tapped,
            platform == TargetPlatform.android ? [0, 0] : isEmpty,
            reason: 'each a single press',
          );
          expect(ownOn(rig), isEmpty);
          expect(rig.pending, isEmpty);
          expect(rig.replied, isEmpty);
          expect(rig.flight.runs.value, isEmpty);
          for (final denial in ReactionDenial.values) {
            expect(rig.told(denial), findsNothing, reason: '$denial');
          }
          await tester.pumpAndSettle();
        }, variant: variant);
    });
}
