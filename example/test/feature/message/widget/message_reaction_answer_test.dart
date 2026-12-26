/// A chat open while the server has not said which reactions there are, and
/// as it says so.
///
/// **Seam:** the chat of [ReactionChatRig] over an [AppReactionSet] whose
/// available reactions change.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageChangeTransition, RenderChatMessageChangeTransition;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionPicture;
import 'package:content_assets/content_assets.dart' show ContentAssetView;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/reaction_chat_rig.dart';
import '../../../support/test_reactions.dart';

void main() {
  const thumb = Reaction.emoji('👍');
  const heart = Reaction.emoji('❤️');
  const fire = Reaction.emoji('🔥');
  final phone = TargetPlatformVariant.only(TargetPlatform.android);

  late ValueNotifier<AvailableReactions> available;

  setUp(() {
    available = ValueNotifier(AvailableReactions.none);
    addTearDown(available.dispose);
  });

  testWidgets('the menu opens at once without a strip before the answer, and '
      'with the server\'s reactions after it', (tester) async {
    final rig = await ReactionChatRig.open(
      tester,
      set: TestReactions.of(available),
    );
    await rig.openMenu();
    expect(rig.menuCopy, findsOneWidget);
    expect(rig.strip, isEmpty);
    await rig.closeMenu();

    available.value = AvailableReactions(const [heart, fire, thumb]);
    await rig.openMenu();
    expect(rig.strip, [heart, fire, thumb]);
  }, variant: phone);

  testWidgets('a chip already there takes its picture as the answer comes', (
    tester,
  ) async {
    await ReactionChatRig.open(
      tester,
      set: TestReactions.of(available),
      reactions: [thumb],
    );
    ContentKey drawn() => tester
        .widget<ContentAssetView>(
          find.descendant(
            of: find.descendant(
              of: find.byType(MessageBubble),
              matching: find.byType(ReactionPicture),
            ),
            matching: find.byType(ContentAssetView),
          ),
        )
        .content;
    expect(drawn(), thumb.key);

    available.value = AvailableReactions(const [thumb]);
    await tester.pumpAndSettle();
    expect(drawn(), AnimatedEmojiPack.stickerFor(thumb.key));
  }, variant: phone);

  testWidgets('a double press puts the first reaction where the chosen one '
      'left the set', (tester) async {
    available.value = AvailableReactions(const [fire, thumb]);
    final rig = await ReactionChatRig.open(
      tester,
      set: TestReactions.of(available),
    );
    await rig.setting.action.set(DoublePressAction.react);
    await rig.setting.reaction.set(heart);
    await rig.pressTwice();
    expect(rig.chat.reactions.effectiveAt(0).own, [fire]);
    await rig.heard();
    await tester.pumpAndSettle();
  }, variant: phone);

  testWidgets("the server's answer on the way leaves the bubble its pace", (
    tester,
  ) async {
    final rig = await ReactionChatRig.open(tester);
    rig.server.requests.latencies[ChatServerRequest.react] = const Duration(
      milliseconds: 100,
    );
    final bubble = tester.renderObject<RenderChatMessageChangeTransition>(
      find.byType(ChatMessageChangeTransition),
    );
    double height() => bubble.lastPaintedBackground.height;
    final before = height();
    await rig.pressTwice();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(rig.pending, isNotEmpty);
    expect(
      height(),
      inExclusiveRange(before, bubble.finalBackgroundRect.height),
    );
    for (var at = 90; at < 250; at += 10) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(rig.pending, isEmpty);
    expect(height(), bubble.finalBackgroundRect.height);
    await tester.pumpAndSettle();
  }, variant: phone);
}
