import 'dart:ui' show Offset, TextDirection;

import 'package:chat_scroll_view/src/chat_list/chat_list_swipe_policy.dart';
import 'package:chat_scroll_view/src/chat_list/chat_swipe_action.dart';
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:meta/meta.dart';

/// Where a row's swipe is ([ChatListSwipe.phase]).
enum ChatListSwipePhase {
  /// No finger on the row.
  idle,

  /// A finger is down, not yet past the slop: the drag may still be the
  /// list's, the pager's or a tap.
  pending,

  /// The row follows the finger, short of the threshold.
  tracking,

  /// The row follows the finger past the threshold: a release commits.
  armed,

  /// The row returns to rest (after a commit or not).
  springing,

  /// The row flies out of the list; the action runs when it is out.
  flying,

  /// The swipe is over.
  settled,
}

/// Why a row may not swipe now: each is a row of [ChatListSwipe]'s table,
/// given at the down or arriving while the finger is down.
enum ChatListSwipeBlock {
  /// Chats are selected (also when the touch began while they were).
  selecting,

  /// A chat preview is up.
  peeking,

  /// A chat is opening.
  opening,

  /// The rows slide to a new order.
  rowsMoving,

  /// Another row's swipe is still running, or this row's swipe-out.
  swipeBusy,

  /// The folder pager owns the horizontal drag.
  pagerOwns,

  /// The list itself is being dragged.
  listDragging,
}

/// What one input to a [ChatListSwipe] asks of its skin.
enum ChatListSwipeEffect {
  /// The drag is the row's: take the pointer from the list.
  claim,

  /// The drag is not the row's: let the pointer go.
  decline,

  /// The threshold was crossed, either way: feel it.
  feel,

  /// Run the action ([ChatListSwipe.offer]).
  commit,
}

/// One touch's swipe of one chat list row, headless: positions, time and
/// velocity in, a phase, the row's [revealed] distance and effects out.
/// The skin draws and animates; it calls [settle] when its spring-back or
/// fly-out ends.
///
/// The drag is the row's once it goes past [slop] along x, more along x
/// than across, toward the row's start (the swipe comes from the end edge:
/// left in left-to-right text, mirrored in right-to-left when the policy
/// says). The row then follows the finger with no clamp but rest.
///
/// | Phase | Trigger | Phase after | Effect |
/// | --- | --- | --- | --- |
/// | idle | [down], nothing blocks | pending | — |
/// | idle | [down], blocked | idle | decline |
/// | pending | [move] within the slop | pending | — |
/// | pending | [move] past the slop, along x toward the start | tracking | claim |
/// | pending | [move] past the slop across, or toward the end | idle | decline |
/// | pending | [up], [cancel] | idle | — |
/// | pending | [block] | idle | decline |
/// | tracking | [move] past the threshold | armed | feel |
/// | armed | [move] back under it | tracking | feel |
/// | tracking | [up] short, no fling | springing | — |
/// | tracking, armed | [up] past, or a fling | springing (spring back) / flying (fly out) | commit (spring back) / — |
/// | tracking, armed | [cancel], [block] | springing | — |
/// | springing | [settle] | settled | — |
/// | flying | [settle] | settled | commit |
/// | any other | any other | unchanged | — |
///
/// A second finger is the recognizer's to ignore: the session follows one
/// pointer, so a [down] while not idle changes nothing.
final class ChatListSwipe {
  /// A swipe of a row offering [offer], [width] wide, under [policy];
  /// [direction] is the text's, [slop] the platform's touch slop in
  /// logical pixels, [devicePixelRatio] converts the fling rule.
  ChatListSwipe({
    required this.offer,
    required this.width,
    this.policy = ChatListSwipePolicy.$Android,
    this.direction = TextDirection.ltr,
    this.slop = 18,
    this.devicePixelRatio = 1,
  });

  /// What the swipe does.
  final ChatSwipeOffer offer;

  /// The row's width.
  final double width;

  /// The rules.
  final ChatListSwipePolicy policy;

  /// The text's direction.
  final TextDirection direction;

  /// How far a finger goes before the drag is anyone's.
  final double slop;

  /// Physical pixels per logical pixel.
  final double devicePixelRatio;

  ChatListSwipePhase _$phase = ChatListSwipePhase.idle;
  Offset _$down = Offset.zero;
  double _$revealed = 0;
  bool _$committed = false;

  /// Where the swipe is.
  ChatListSwipePhase get phase => _$phase;

  /// How far the row is moved from rest, toward its start: never negative.
  double get revealed => _$revealed;

  /// The row's horizontal move on screen: negative to the left.
  double get dx => _$revealed * _toStart;

  /// The distance past which a release commits.
  double get threshold => width * policy.threshold;

  /// Whether a release now commits by distance.
  bool get armed => _$phase == ChatListSwipePhase.armed;

  /// Whether the action ran or runs at the end of the fly-out.
  bool get committed => _$committed;

  /// Whether the row follows the finger.
  bool get following =>
      _$phase == ChatListSwipePhase.tracking ||
      _$phase == ChatListSwipePhase.armed;

  // The screen sign of a move toward the row's start.
  double get _toStart =>
      direction == TextDirection.rtl && policy.mirrorInRtl ? 1 : -1;

  /// A finger down at [position]; [blocks] are the reasons it may not
  /// swipe now.
  ChatListSwipeEffect? down(
    Offset position, {
    Set<ChatListSwipeBlock> blocks = const {},
  }) {
    if (_$phase != ChatListSwipePhase.idle) return null;
    if (!policy.swipes || blocks.isNotEmpty) {
      return ChatListSwipeEffect.decline;
    }
    _$down = position;
    _$phase = ChatListSwipePhase.pending;
    return null;
  }

  /// The finger at [position].
  ChatListSwipeEffect? move(Offset position) {
    final delta = position - _$down;
    final along = delta.dx * _toStart;
    switch (_$phase) {
      case ChatListSwipePhase.pending:
        if (delta.dx.abs() <= slop && delta.dy.abs() <= slop) return null;
        if (delta.dy.abs() >= delta.dx.abs() || along <= 0) {
          _$phase = ChatListSwipePhase.idle;
          return ChatListSwipeEffect.decline;
        }
        // The row takes the whole distance from the down, slop included:
        // it jumps to the finger rather than lagging it.
        _$revealed = along;
        _$phase = _$revealed >= threshold
            ? ChatListSwipePhase.armed
            : ChatListSwipePhase.tracking;
        return ChatListSwipeEffect.claim;
      case ChatListSwipePhase.tracking || ChatListSwipePhase.armed:
        _$revealed = along < 0 ? 0 : along;
        final armed = _$revealed >= threshold;
        if (armed == this.armed) return null;
        _$phase = armed
            ? ChatListSwipePhase.armed
            : ChatListSwipePhase.tracking;
        return policy.feelsThreshold ? ChatListSwipeEffect.feel : null;
      case ChatListSwipePhase.idle ||
          ChatListSwipePhase.springing ||
          ChatListSwipePhase.flying ||
          ChatListSwipePhase.settled:
        return null;
    }
  }

  /// The finger lifted, moving at [velocity] (logical pixels per second).
  ChatListSwipeEffect? up([Offset velocity = Offset.zero]) {
    switch (_$phase) {
      case ChatListSwipePhase.pending:
        _$phase = ChatListSwipePhase.idle;
        return null;
      case ChatListSwipePhase.tracking || ChatListSwipePhase.armed:
        if (!armed && !_flung(velocity)) {
          _$phase = ChatListSwipePhase.springing;
          return null;
        }
        _$committed = true;
        switch (offer.commit) {
          case ChatSwipeCommit.springBack:
            _$phase = ChatListSwipePhase.springing;
            return ChatListSwipeEffect.commit;
          case ChatSwipeCommit.flyOut:
            _$phase = ChatListSwipePhase.flying;
            return null;
        }
      case ChatListSwipePhase.idle ||
          ChatListSwipePhase.springing ||
          ChatListSwipePhase.flying ||
          ChatListSwipePhase.settled:
        return null;
    }
  }

  bool _flung(Offset velocity) {
    final along = velocity.dx * _toStart * devicePixelRatio;
    return _$revealed > 0 &&
        along >= policy.flingVelocity &&
        velocity.dx.abs() > velocity.dy.abs();
  }

  /// The pointer was cancelled: no commit.
  ChatListSwipeEffect? cancel() {
    switch (_$phase) {
      case ChatListSwipePhase.pending:
        _$phase = ChatListSwipePhase.idle;
      case ChatListSwipePhase.tracking || ChatListSwipePhase.armed:
        _$phase = ChatListSwipePhase.springing;
      case ChatListSwipePhase.idle ||
          ChatListSwipePhase.springing ||
          ChatListSwipePhase.flying ||
          ChatListSwipePhase.settled:
        break;
    }
    return null;
  }

  /// [reason] arrived while the finger is down (selection turned on, the
  /// pager took the drag): a pending drag is let go, a following row
  /// springs back without a commit.
  ChatListSwipeEffect? block(ChatListSwipeBlock reason) {
    switch (_$phase) {
      case ChatListSwipePhase.pending:
        _$phase = ChatListSwipePhase.idle;
        return ChatListSwipeEffect.decline;
      case ChatListSwipePhase.tracking || ChatListSwipePhase.armed:
        _$phase = ChatListSwipePhase.springing;
        return null;
      case ChatListSwipePhase.idle ||
          ChatListSwipePhase.springing ||
          ChatListSwipePhase.flying ||
          ChatListSwipePhase.settled:
        return null;
    }
  }

  /// The skin's spring-back or fly-out ended: the swipe is over, and a
  /// fly-out's action runs now.
  ChatListSwipeEffect? settle() {
    switch (_$phase) {
      case ChatListSwipePhase.springing:
        _$phase = ChatListSwipePhase.settled;
        _$revealed = 0;
        return null;
      case ChatListSwipePhase.flying:
        _$phase = ChatListSwipePhase.settled;
        _$revealed = width;
        return ChatListSwipeEffect.commit;
      case ChatListSwipePhase.idle ||
          ChatListSwipePhase.pending ||
          ChatListSwipePhase.tracking ||
          ChatListSwipePhase.armed ||
          ChatListSwipePhase.settled:
        return null;
    }
  }
}

/// A row's swipe as the controller holds it, for the swipe listeners and
/// the host's commit: the [chat] (null for the archive row), its [offer]
/// and its [phase].
@immutable
final class ChatListSwipeState {
  /// The swipe of [chat]'s row (null: the archive row) offering [offer],
  /// at [phase].
  const ChatListSwipeState({
    required this.chat,
    required this.offer,
    required this.phase,
  });

  /// The swiped chat; null for the archive row.
  final CachedChatId? chat;

  /// What the swipe does.
  final ChatSwipeOffer offer;

  /// Where it is.
  final ChatListSwipePhase phase;

  /// This state at [phase].
  ChatListSwipeState at(ChatListSwipePhase phase) =>
      ChatListSwipeState(chat: chat, offer: offer, phase: phase);

  @override
  bool operator ==(Object other) =>
      other is ChatListSwipeState &&
      other.chat == chat &&
      other.offer == offer &&
      other.phase == phase;

  @override
  int get hashCode => Object.hash(chat, offer, phase);

  @override
  String toString() =>
      'ChatListSwipeState(${chat ?? 'archive row'}, $offer, ${phase.name})';
}
