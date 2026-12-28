import 'dart:async';

import 'package:chat_ui/src/playback/chat_item_playback.dart';
import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:chat_ui/src/raise/chat_raise_policy.dart';
import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:content_model/content_model.dart' show MediaItemKind;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';

/// Raising the phone to the ear in one chat: what waits to be heard plays, or
/// a voice message is recorded, by a [ChatRaisePolicy].
///
/// ```dart
/// final raise = ChatRaiseCoordinator(
///   detector: detector, // the one the app's arbiter was given
///   policy: ChatRaisePolicy.of(platform),
///   playback: items,
///   record: record,
///   entries: () => loadedOldestFirst,
///   facts: () => ChatRaiseFacts(hasText: composer.hasText),
/// );
/// // As the chat comes to the front and as it leaves it:
/// raise.isInFront = readGate.value;
/// ```
///
/// The app has one detector and one arbiter; there is a coordinator per open
/// chat, and only the chat in front hears of a raise. The arbiter moves the
/// sound to the ear and ends what records there; this starts things, and ends
/// what the arbiter does not know of yet.
final class ChatRaiseCoordinator {
  /// The raises of [detector] over a chat whose rows play by [playback] and
  /// whose control is [record], null in one nobody may write to.
  ///
  /// [entries] are the chat's loaded items, the oldest first. [facts] is how
  /// the chat stands now, asked with every reading while the phone is near:
  /// the host fills in its input, its panel and its search, and `mayRecord`
  /// as whether the user may write here. What the player and [record] know is
  /// filled in here.
  ChatRaiseCoordinator({
    required RaiseDetector detector,
    required this.policy,
    required ChatItemPlayback playback,
    required Iterable<ChatPlaybackEntry> Function() entries,
    required ValueGetter<ChatRaiseFacts> facts,
    ChatRecordController? record,
  }) : _detector = detector,
       _playback = playback,
       _entries = entries,
       _facts = facts,
       _record = record;

  /// The rules; another one holds from the next raise.
  ChatRaisePolicy policy;

  final RaiseDetector _detector;
  final ChatItemPlayback _playback;
  final Iterable<ChatPlaybackEntry> Function() _entries;
  final ValueGetter<ChatRaiseFacts> _facts;
  final ChatRecordController? _record;

  late final RaiseSurface _surface = RaiseSurface(
    mayStart: () => _next() != ChatRaiseAction.none,
    onRaised: _onRaised,
    onLowered: _onLowered,
  );

  /// The recording that waits for its time.
  Timer? _waiting;
  bool _isInFront = false;
  bool _isDisposed = false;

  /// Whether the chat is what its user looks at: not covered by another page,
  /// a menu or a preview, and the app in the foreground. Leaving the front is
  /// as lowering the phone.
  bool get isInFront => _isInFront;
  set isInFront(bool value) {
    if (_isDisposed || value == _isInFront) return;
    _isInFront = value;
    if (value) return _detector.enter(_surface);
    _detector.leave(_surface);
    _onLowered();
  }

  ChatRaiseAction _next() {
    if (_isDisposed) return ChatRaiseAction.none;
    final facts = _facts();
    return policy.actionOf(
      facts.copyWith(
        isPlayerBusy: facts.isPlayerBusy || _isPlayerBusy,
        take: _take,
        mayRecord: facts.mayRecord && (_record?.mayRecordVoice ?? false),
      ),
      hasUnheard: () => _firstUnheard != null,
    );
  }

  bool get _isPlayerBusy =>
      [_playback.player.voice, _playback.player.music].any(
        (slot) => switch (slot.state.value) {
          PlaybackSlotState$Loading() ||
          PlaybackSlotState$Playing() ||
          PlaybackSlotState$Paused() => true,
          PlaybackSlotState$Empty() || PlaybackSlotState$Failed() => false,
        },
      );

  ChatRaiseTake get _take {
    final record = _record;
    if (record == null) return ChatRaiseTake.none;
    // The session is the app's: another chat's recording is one too.
    if (record.value.isElsewhere) return ChatRaiseTake.recording;
    return switch (record.value.phase) {
      RecordPhase$Idle() || RecordPhase$Refused() => ChatRaiseTake.none,
      RecordPhase$Paused() ||
      RecordPhase$Preview() ||
      RecordPhase$DictationPaused() =>
        record.isRaised ? ChatRaiseTake.raised : ChatRaiseTake.byHand,
      RecordPhase$Starting() ||
      RecordPhase$RecordingHeld() ||
      RecordPhase$RecordingLocked() ||
      RecordPhase$DictatingHeld() ||
      RecordPhase$DictatingLocked() ||
      RecordPhase$Finishing() => ChatRaiseTake.recording,
    };
  }

  /// One heard once opens on a surface of its own, never by a raise.
  ChatPlaybackEntry? get _firstUnheard => _entries()
      .where(
        (entry) =>
            entry.isIncoming &&
            !entry.isOpened &&
            !entry.item.lifetime.isLimited &&
            switch (entry.item.kind) {
              MediaItemKind.voice || MediaItemKind.round => true,
              _ => false,
            },
      )
      .firstOrNull;

  void _onRaised(Duration recordAfter) {
    _waiting?.cancel();
    switch (_next()) {
      case ChatRaiseAction.none:
        break;
      case ChatRaiseAction.resume:
        _record?.resumeRaised();
      case ChatRaiseAction.play:
        if (_firstUnheard case final entry?) {
          _playback.start(entry.item.id, how: PlaybackStart.raised);
        }
      case ChatRaiseAction.record:
        if (recordAfter <= Duration.zero) {
          _record?.start(raised: true);
          return;
        }
        // The chat may have changed by then.
        _waiting = Timer(recordAfter, () {
          if (_next() == ChatRaiseAction.record) _record?.start(raised: true);
        });
    }
  }

  void _onLowered() {
    _waiting?.cancel();
    _waiting = null;
    _record?.lowered();
  }

  /// The chat is closed. Idempotent.
  void dispose() {
    isInFront = false;
    _isDisposed = true;
  }
}
