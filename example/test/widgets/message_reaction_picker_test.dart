/// The message menu's reactions in every state of the chat, the full picker
/// over it, the device's recents, and where each denial shows.
///
/// **Seam:** `ReactionChatRig`: a row of a mounted `ChatScrollView` under the
/// app's surfaces, over the fake server; observed through the widget tree,
/// the server and the recents store.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/demo_reaction_set.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart' show expectChromeText;
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_catalog/panel_catalog.dart';

import '../support/reaction_chat_rig.dart';

final List<Reaction> _set = const DemoReactionSet().order;
const _custom = ReactionChatRig.custom;

void main() {
  // One row per state of the chat; the strip draws the first of `offered`
  // its width holds.
  group('the strip', () {
    final rows =
        <
          ({
            String name,
            ReactionCapabilities rights,
            List<Reaction> recents,
            List<Reaction> onMessage,
            List<Reaction> offered,
            bool expands,
            bool flat,
          })
        >[
          (
            name: 'all: the recents, then the set',
            rights: const ReactionCapabilities(),
            recents: [_custom, _set[9]],
            onMessage: const [],
            offered: [_custom, _set[9], ..._set.take(3)],
            expands: true,
            flat: false,
          ),
          (
            name: 'all without the custom right: no custom recent',
            rights: const ReactionCapabilities(
              customReactions: Capability.denied(DenialReason.everyone()),
            ),
            recents: [_custom, _set[9]],
            onMessage: const [],
            offered: [_set[9], ..._set.take(3)],
            expands: true,
            flat: false,
          ),
          (
            name: 'a short list: itself, no control',
            rights: ReactionCapabilities(
              reactionsMode: ReactionsMode.list([_set[4], _custom, _set[2]]),
              customReactions: const Capability.denied(DenialReason.everyone()),
            ),
            recents: [_set[9]],
            onMessage: const [],
            offered: [_set[4], _custom, _set[2]],
            expands: false,
            flat: false,
          ),
          (
            name: 'a list of 20: opens one grid',
            rights: ReactionCapabilities(
              reactionsMode: ReactionsMode.list(_set.take(20).toList()),
            ),
            recents: [_set[9]],
            onMessage: const [],
            offered: _set.take(5).toList(),
            expands: true,
            flat: true,
          ),
          (
            name: "the distinct limit: the message's own, no control",
            rights: const ReactionCapabilities(distinctReactionsMax: 2),
            recents: [_set[9]],
            onMessage: [_set[7], _set[5]],
            offered: [_set[7], _set[5]],
            expands: false,
            flat: false,
          ),
          (
            name: 'off: none',
            rights: const ReactionCapabilities(
              reactionsMode: ReactionsMode.none(),
            ),
            recents: [_set[9]],
            onMessage: [_set[7]],
            offered: const [],
            expands: false,
            flat: false,
          ),
          (
            name: 'no right to react: none',
            rights: const ReactionCapabilities(
              canReact: Capability.denied(DenialReason.everyone()),
            ),
            recents: [_set[9]],
            onMessage: [_set[7]],
            offered: const [],
            expands: false,
            flat: false,
          ),
        ];
    for (final row in rows) {
      testWidgets(row.name, (tester) async {
        final rig = await ReactionChatRig.open(
          tester,
          rights: row.rights,
          recents: row.recents,
          reactions: row.onMessage,
        );
        await rig.openMenu();
        expect(rig.strip.take(row.offered.length), row.offered);
        if (!row.expands) expect(rig.strip, hasLength(row.offered.length));
        expect(rig.expand, row.expands ? findsOneWidget : findsNothing);
        if (!row.expands) return;
        await rig.openPicker();
        expect(rig.sections.length == 1, row.flat);
        if (!row.flat) {
          expectChromeText(tester, within: find.byType(ReactionPicker));
        }
      });
    }
  });

  testWidgets('a burst on the control opens one picker', (tester) async {
    final rig = await ReactionChatRig.open(tester);
    await rig.openMenu();
    final at = tester.getCenter(rig.expand);
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(find.byType(ReactionPicker), findsOneWidget);
    expect(rig.transfers.jobs, isEmpty);
  });

  testWidgets('a pick in the picker sets the reaction, flies from its cell '
      'and is first in the next strip', (tester) async {
    final rig = await ReactionChatRig.open(tester);
    await rig.openMenu();
    await rig.openPicker();
    final grid = tester.getRect(find.byType(PanelCatalogViewport));
    // The tenth of the set: the second cell of the second row.
    final at = grid.topLeft + const Offset(5 + 36.25 * 1.5, 50 + 18 + 36);
    await tester.tapAt(at);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final run = rig.flight.runs.value.single;
    expect(run.reaction, _set[9]);
    expect(run.picture, isNotNull);
    await tester.pumpAndSettle();
    await rig.heard();
    expect(rig.chip(_set[9]), findsOneWidget);
    expect(rig.server.reactionsOf(ReactionChatRig.chatId, 0)?.own, [_set[9]]);

    await rig.openMenu();
    expect(rig.strip.first, _set[9]);
  });

  testWidgets('a pick from the search is not a recent one', (tester) async {
    final rig = await ReactionChatRig.open(tester);
    await rig.openMenu();
    await rig.openPicker();
    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'x');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    final grid = tester.getRect(find.byType(PanelCatalogViewport));
    await tester.tapAt(grid.topLeft + const Offset(23, 68));
    await tester.pumpAndSettle();
    await rig.heard();
    expect(rig.chip(_set[20]), findsOneWidget);
    expect(rig.recents.recents(SemanticKind.reaction), isEmpty);
  });

  testWidgets('taking a reaction off does not make it a recent one', (
    tester,
  ) async {
    final rig = await ReactionChatRig.open(tester);
    rig.chat.reactions.react(0, _set[3], ReactionTrigger.pick);
    await rig.heard();
    await tester.pumpAndSettle();
    await rig.openMenu();
    await tester.tap(rig.slot(_set[3]));
    await tester.pumpAndSettle();
    await rig.heard();
    expect(rig.chip(_set[3]), findsNothing);
    expect(rig.recents.recents(SemanticKind.reaction), isEmpty);
  });
}
