import 'package:chat_ui/src/playback/chat_item_playback.dart';
import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:content_model/content_model.dart' show MediaItemKind;
import 'package:message_media/message_media.dart' show MediaStartCandidate;
import 'package:mpx_core/mpx_core.dart' show RecordPhase$Idle;
import 'package:mpx_player/mpx_player.dart';

/// A press of a volume key in one chat starts the round video on screen with
/// its sound, by the player's `PlaybackVolumeKeyRule`. A press that starts
/// nothing changes the volume, as ever.
///
/// ```dart
/// final start = ChatVolumeKeyStart(
///   keys: keys,
///   playback: items,
///   candidates: mediaState.startCandidates,
/// );
/// // As the chat comes to the front and as it leaves it:
/// start.isInFront = readGate.value;
/// ```
final class ChatVolumeKeyStart {
  /// The presses of [keys] over a chat whose rows play by [playback].
  /// [candidates] are what of it shows, from the top down
  /// (`MessageMediaState.startCandidates`); [record] is the chat's control,
  /// where it has one: over a recording or a take nothing starts.
  ChatVolumeKeyStart({
    required PlaybackVolumeKeys keys,
    required ChatItemPlayback playback,
    required Iterable<MediaStartCandidate> Function() candidates,
    ChatRecordController? record,
  }) : _keys = keys,
       _playback = playback,
       _candidates = candidates,
       _record = record;

  final PlaybackVolumeKeys _keys;
  final ChatItemPlayback _playback;
  final Iterable<MediaStartCandidate> Function() _candidates;
  final ChatRecordController? _record;
  bool _isInFront = false;
  bool _isDisposed = false;

  /// Whether the chat is what its user looks at; the keys are heard only then.
  bool get isInFront => _isInFront;
  set isInFront(bool value) {
    if (_isDisposed || value == _isInFront) return;
    _isInFront = value;
    value ? _keys.addListener(_pressed) : _keys.removeListener(_pressed);
  }

  bool _pressed() {
    if (_record?.value.phase case final phase?
        when phase is! RecordPhase$Idle) {
      return false;
    }
    final id = _playback.player.volumeKeyPressed([
      for (final it in _candidates())
        // A video plays in the viewer, one played once on its own surface.
        if (it.kind == MediaItemKind.round &&
            !it.lifetime.isLimited &&
            !it.isSending)
          PlaybackSighting(it.id, share: it.visible, isListened: it.isOpened),
    ]);
    if (id == null) return false;
    _playback.start(id);
    return true;
  }

  /// The chat is closed. Idempotent.
  void dispose() {
    isInFront = false;
    _isDisposed = true;
  }
}
