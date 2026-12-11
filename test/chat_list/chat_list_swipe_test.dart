import 'dart:ui' show Offset, TextDirection;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

/// A row's swipe session: one test per row of `ChatListSwipe`'s
/// phase × trigger table, the commit rules, RTL, and the controller's
/// one-at-a-time guard with its burst.
void main() {
  const pin = ChatSwipeOffer(ChatSwipeForm.pin, ChatSwipeCommit.springBack);
  const archive = ChatSwipeOffer(ChatSwipeForm.archive, ChatSwipeCommit.flyOut);
  const start = Offset(300, 100);
  // A 400 wide row: the threshold is at 180.
  ChatListSwipe swipe({
    ChatSwipeOffer offer = pin,
    TextDirection direction = TextDirection.ltr,
    ChatListSwipePolicy policy = ChatListSwipePolicy.$Android,
    double dpr = 1,
  }) => ChatListSwipe(
    offer: offer,
    width: 400,
    policy: policy,
    direction: direction,
    slop: 18,
    devicePixelRatio: dpr,
  );

  // A session already following the finger, [by] toward the start.
  ChatListSwipe following(double by, {ChatSwipeOffer offer = pin}) {
    final session = swipe(offer: offer)..down(start);
    expect(
      session.move(start - const Offset(20, 0)),
      ChatListSwipeEffect.claim,
    );
    session.move(start - Offset(by, 0));
    return session;
  }

  group('idle', () {
    test('down, nothing blocks: pending', () {
      final session = swipe();
      expect(session.down(start), isNull);
      expect(session.phase, ChatListSwipePhase.pending);
    });

    for (final block in ChatListSwipeBlock.values) {
      test('down while ${block.name}: declined, idle', () {
        final session = swipe();
        expect(
          session.down(start, blocks: {block}),
          ChatListSwipeEffect.decline,
        );
        expect(session.phase, ChatListSwipePhase.idle);
        expect(session.move(start - const Offset(200, 0)), isNull);
        expect(session.phase, ChatListSwipePhase.idle);
      });
    }

    test('a policy without swipes declines', () {
      final session = swipe(policy: ChatListSwipePolicy.none);
      expect(session.down(start), ChatListSwipeEffect.decline);
    });
  });

  group('pending', () {
    test('a move within the slop stays pending', () {
      final session = swipe()..down(start);
      expect(session.move(start - const Offset(18, 10)), isNull);
      expect(session.phase, ChatListSwipePhase.pending);
    });

    test('past the slop toward the start: claimed, the row at the finger', () {
      final session = swipe()..down(start);
      expect(
        session.move(start - const Offset(20, 5)),
        ChatListSwipeEffect.claim,
      );
      expect(session.phase, ChatListSwipePhase.tracking);
      expect(session.revealed, 20);
      expect(session.dx, -20);
    });

    test('past the slop across: declined', () {
      final session = swipe()..down(start);
      expect(
        session.move(start + const Offset(-10, 30)),
        ChatListSwipeEffect.decline,
      );
      expect(session.phase, ChatListSwipePhase.idle);
    });

    test('past the slop toward the end: declined', () {
      final session = swipe()..down(start);
      expect(
        session.move(start + const Offset(30, 0)),
        ChatListSwipeEffect.decline,
      );
      expect(session.phase, ChatListSwipePhase.idle);
    });

    test('up: a tap, idle with no effect', () {
      final session = swipe()..down(start);
      expect(session.up(), isNull);
      expect(session.phase, ChatListSwipePhase.idle);
    });

    test('cancel: idle', () {
      final session = swipe()..down(start);
      expect(session.cancel(), isNull);
      expect(session.phase, ChatListSwipePhase.idle);
    });

    test('the pager claims: declined', () {
      final session = swipe()..down(start);
      expect(
        session.block(ChatListSwipeBlock.pagerOwns),
        ChatListSwipeEffect.decline,
      );
      expect(session.phase, ChatListSwipePhase.idle);
    });

    test('a second down changes nothing', () {
      final session = swipe()..down(start);
      expect(session.down(start + const Offset(0, 50)), isNull);
      expect(
        session.move(start - const Offset(20, 0)),
        ChatListSwipeEffect.claim,
      );
    });
  });

  group('tracking and armed', () {
    test('the row follows the finger, no clamp but rest', () {
      final session = following(100);
      expect(session.revealed, 100);
      session.move(start - const Offset(390, 0));
      expect(session.revealed, 390);
      session.move(start + const Offset(40, 0));
      expect(session.revealed, 0);
    });

    test('crossing the threshold is felt each way', () {
      final session = following(100);
      expect(
        session.move(start - const Offset(180, 0)),
        ChatListSwipeEffect.feel,
      );
      expect(session.phase, ChatListSwipePhase.armed);
      expect(session.move(start - const Offset(250, 0)), isNull);
      expect(
        session.move(start - const Offset(179, 0)),
        ChatListSwipeEffect.feel,
      );
      expect(session.phase, ChatListSwipePhase.tracking);
    });

    test('no feel when the policy says so', () {
      final session =
          ChatListSwipe(
              offer: pin,
              width: 400,
              policy: const ChatListSwipePolicy(feelsThreshold: false),
            )
            ..down(start)
            ..move(start - const Offset(20, 0));
      expect(session.move(start - const Offset(200, 0)), isNull);
      expect(session.phase, ChatListSwipePhase.armed);
    });

    test('lift short, slow: springs back without a commit', () {
      final session = following(100);
      expect(session.up(const Offset(-500, 0)), isNull);
      expect(session.phase, ChatListSwipePhase.springing);
      expect(session.committed, isFalse);
      expect(session.settle(), isNull);
      expect(session.phase, ChatListSwipePhase.settled);
    });

    test('lift past, spring-back action: commits on release', () {
      final session = following(200);
      expect(session.up(), ChatListSwipeEffect.commit);
      expect(session.phase, ChatListSwipePhase.springing);
      expect(session.committed, isTrue);
      expect(session.settle(), isNull);
      expect(session.phase, ChatListSwipePhase.settled);
    });

    test('lift past, fly-out action: commits when out', () {
      final session = following(200, offer: archive);
      expect(session.up(), isNull);
      expect(session.phase, ChatListSwipePhase.flying);
      expect(session.settle(), ChatListSwipeEffect.commit);
      expect(session.phase, ChatListSwipePhase.settled);
      expect(session.revealed, 400);
    });

    test('a fling commits short of the threshold', () {
      final session = following(60);
      expect(session.up(const Offset(-3500, 100)), ChatListSwipeEffect.commit);
    });

    test('the fling is in physical pixels', () {
      final session = swipe(dpr: 3)
        ..down(start)
        ..move(start - const Offset(60, 0));
      expect(session.up(const Offset(-1200, 0)), ChatListSwipeEffect.commit);
    });

    test('a fling slower than its rule, or more across, does not', () {
      expect(following(60).up(const Offset(-3400, 0)), isNull);
      expect(following(60).up(const Offset(-3600, -3700)), isNull);
      expect(following(60).up(const Offset(3600, 0)), isNull);
    });

    test('cancel springs back without a commit', () {
      final session = following(200);
      expect(session.cancel(), isNull);
      expect(session.phase, ChatListSwipePhase.springing);
      expect(session.committed, isFalse);
    });

    test('selection turning on springs back without a commit', () {
      final session = following(200);
      expect(session.block(ChatListSwipeBlock.selecting), isNull);
      expect(session.phase, ChatListSwipePhase.springing);
      expect(session.up(), isNull);
      expect(session.committed, isFalse);
    });
  });

  group('springing, flying, settled', () {
    test('moves, lifts and downs change nothing', () {
      final session = following(200, offer: archive)..up();
      expect(session.move(start), isNull);
      expect(session.up(), isNull);
      expect(session.down(start), isNull);
      expect(session.cancel(), isNull);
      expect(session.block(ChatListSwipeBlock.selecting), isNull);
      expect(session.phase, ChatListSwipePhase.flying);
      session.settle();
      expect(session.settle(), isNull);
      expect(session.phase, ChatListSwipePhase.settled);
    });
  });

  group('right to left', () {
    test('mirrored: the row swipes from the left edge', () {
      final session = swipe(direction: TextDirection.rtl)..down(start);
      expect(
        session.move(start - const Offset(30, 0)),
        ChatListSwipeEffect.decline,
      );
      final mirrored = swipe(direction: TextDirection.rtl)..down(start);
      expect(
        mirrored.move(start + const Offset(30, 0)),
        ChatListSwipeEffect.claim,
      );
      expect(mirrored.dx, 30);
      expect(mirrored.up(const Offset(3600, 0)), ChatListSwipeEffect.commit);
    });

    test('not mirrored when the policy says so', () {
      final session = swipe(
        direction: TextDirection.rtl,
        policy: const ChatListSwipePolicy(mirrorInRtl: false),
      )..down(start);
      expect(
        session.move(start - const Offset(30, 0)),
        ChatListSwipeEffect.claim,
      );
    });
  });

  group('controller', () {
    test('one swipe at a time; selection, opening and lifts block', () {
      final controller = ChatListController();
      addTearDown(controller.dispose);
      final heard = <ChatListSwipeState?>[];
      controller.addSwipeListener(heard.add);
      expect(controller.swipeBlocks, isEmpty);
      expect(controller.startSwipe(chatId(1), pin), isTrue);
      expect(controller.swiping, isTrue);
      expect(controller.swipeBlocks, {ChatListSwipeBlock.swipeBusy});
      expect(controller.startSwipe(chatId(2), pin), isFalse);
      // A long press does nothing while a row follows the finger.
      expect(controller.hold(chat(3)), isFalse);
      expect(controller.selecting, isFalse);
      controller.reportSwipe(ChatListSwipePhase.springing);
      expect(controller.swiping, isFalse);
      controller.reportSwipe(ChatListSwipePhase.settled);
      expect(controller.swipe, isNull);
      expect(heard, [
        ChatListSwipeState(
          chat: chatId(1),
          offer: pin,
          phase: ChatListSwipePhase.tracking,
        ),
        ChatListSwipeState(
          chat: chatId(1),
          offer: pin,
          phase: ChatListSwipePhase.springing,
        ),
        null,
      ]);
      controller.hold(chat(3));
      expect(controller.swipeBlocks, {ChatListSwipeBlock.selecting});
      expect(controller.startSwipe(chatId(1), pin), isFalse);
    });

    test('commit hands the swipe to the host', () {
      final commits = <ChatListSwipeState>[];
      final controller = ChatListController(onSwipe: commits.add);
      addTearDown(controller.dispose);
      expect(controller.commitSwipe(), isFalse);
      controller.startSwipe(chatId(1), archive);
      controller.reportSwipe(ChatListSwipePhase.flying);
      expect(controller.commitSwipe(), isTrue);
      expect(commits.single.chat, chatId(1));
      expect(commits.single.offer, archive);
    });

    test('the setting, the default and the place', () {
      final controller = ChatListController();
      addTearDown(controller.dispose);
      const android = ChatListSwipePolicy.$Android;
      expect(controller.swipeActionUnder(android), ChatSwipeAction.archive);
      expect(
        controller.swipeActionUnder(ChatListSwipePolicy.$Desktop),
        ChatSwipeAction.none,
      );
      expect(controller.swipeOf(chat(1), policy: android), archive);
      expect(controller.canSwipe(chat(1), policy: android), isTrue);
      controller.swipeAction = ChatSwipeAction.pin;
      expect(controller.swipeOf(chat(1), policy: android), pin);
      expect(
        controller.swipeActionUnder(ChatListSwipePolicy.$Desktop),
        ChatSwipeAction.pin,
      );
      expect(
        controller.swipeActionUnder(ChatListSwipePolicy.none),
        ChatSwipeAction.none,
      );
      controller.showFolder(ChatFolder.archive);
      expect(
        controller.swipeOf(
          chat(1, folder: ChatFolder.archive),
          policy: android,
        ),
        const ChatSwipeOffer(ChatSwipeForm.unarchive, ChatSwipeCommit.flyOut),
      );
      controller.swipeAction = ChatSwipeAction.none;
      expect(controller.canSwipe(chat(1), policy: android), isFalse);
    });

    test('silent after dispose', () {
      final controller = ChatListController()..dispose();
      expect(controller.startSwipe(chatId(1), pin), isFalse);
      expect(controller.commitSwipe(), isFalse);
      expect(
        controller.canSwipe(chat(1), policy: ChatListSwipePolicy.$Android),
        isFalse,
      );
    });

    test('burst: five quick swipes on one row commit once', () {
      final commits = <ChatListSwipeState>[];
      final controller = ChatListController(onSwipe: commits.add);
      addTearDown(controller.dispose);
      // Each swipe flies the row out; the first is still flying while the
      // others come, so they are refused at the claim.
      final sessions = <ChatListSwipe>[];
      for (var i = 0; i < 5; i++) {
        final session = swipe(offer: archive)
          ..down(start, blocks: controller.swipeBlocks);
        if (session.move(start - const Offset(250, 0)) ==
                ChatListSwipeEffect.claim &&
            controller.startSwipe(chatId(1), archive)) {
          session.up();
          controller.reportSwipe(session.phase);
          sessions.add(session);
        }
      }
      expect(sessions, hasLength(1));
      if (sessions.single.settle() == ChatListSwipeEffect.commit) {
        controller.commitSwipe();
      }
      controller.reportSwipe(ChatListSwipePhase.settled);
      expect(commits, hasLength(1));
    });
  });
}
