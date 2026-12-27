import 'package:chat_ui/src/listeners/controller_listeners.dart';
import 'package:chat_ui/src/listeners/derived_value.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';

/// The recorded take that is heard before it is sent, as a slot a player bar
/// shows (`PlayerBarController.preview`).
///
/// The take plays by the record session's own player, never by the shared
/// one: this only reads the session's phase and hands it what the bar asks. It
/// holds the take from its first play until it is sent, thrown away or
/// recorded on, or [close] is called. A take has no neighbours, no speed and
/// no repeat, so those calls do nothing.
final class RecordPreviewSlot implements PlaybackSlot {
  /// The preview of [session], on any platform.
  RecordPreviewSlot(this._session) {
    _session.phase.addListener(_look);
    _look();
  }

  /// The preview of [session], where its platform has it in the bar
  /// ([RecordSkinPolicy.previewInBar]); null elsewhere.
  static RecordPreviewSlot? of(RecordSession session) =>
      session.skin.previewInBar ? RecordPreviewSlot(session) : null;

  final RecordSession _session;
  final ControllerValue<PlaybackSlotState> _$state = ControllerValue(
    const PlaybackSlotState$Empty(),
  );

  /// The take that was played, until it goes; by its file.
  String? _played;
  bool _playsAfterHold = false;

  RecordPhase$Preview? get _preview => switch (_session.phase.value) {
    final RecordPhase$Preview preview => preview,
    _ => null,
  };

  void _look() {
    final preview = _preview;
    final playback = preview?.playback;
    if (preview == null || playback == null) {
      _played = null;
      _$state.value = const PlaybackSlotState$Empty();
      return;
    }
    final take = preview.take;
    if (playback.isPlaying) _played = take.path;
    if (_played != take.path) {
      _$state.value = const PlaybackSlotState$Empty();
      return;
    }
    final item = PlaybackItem(
      key: PlaybackItemKey('${preview.ownerKey}', 'take:${take.path}'),
      kind: switch (take.kind) {
        RecordKind.voice => SoundKind.voiceMessage,
        RecordKind.round => SoundKind.roundMessage,
      },
      media: MediaKey.remote('take:${take.path}'),
      mimeType: switch (take.kind) {
        RecordKind.voice => 'audio/ogg',
        RecordKind.round => 'video/mp4',
      },
      duration: take.duration,
    );
    // The place it is at is no part of the state: it moves with every frame.
    _$state.value = playback.isPlaying
        ? PlaybackSlotState$Playing(item, duration: take.duration)
        : PlaybackSlotState$Paused(item, duration: take.duration);
  }

  @override
  PlaybackSlotKind get kind => PlaybackSlotKind.voice;

  @override
  ValueListenable<PlaybackSlotState> get state => _$state;

  @override
  Duration get position => _preview?.playback?.position ?? Duration.zero;

  @override
  ValueListenable<PlayerState?> get picture => const StillValue(null);

  // The session's own player tells none.
  @override
  ValueListenable<PlaybackLevel?> get level => const StillValue(null);

  @override
  ValueListenable<PlaybackQueue?> get queue => const StillValue(null);

  bool get _holds => state.value is PlaybackSlotState$Holding;

  @override
  void play() {
    if (_holds) _session.playPreview();
  }

  @override
  void pause() {
    if (_holds) _session.pausePreview();
  }

  @override
  void seekTo(Duration position) {
    if (_holds) _session.seekPreview(position);
  }

  @override
  void holdPosition({bool pauses = false}) {
    _playsAfterHold = state.value.isOn;
    if (pauses) pause();
  }

  @override
  void releasePosition({bool plays = false}) {
    if (_playsAfterHold || plays) play();
    _playsAfterHold = false;
  }

  /// Leaves the bar: the take is paused where it is, and waits on.
  @override
  void close() {
    if (!_holds) return;
    _session.pausePreview();
    _played = null;
    _look();
  }

  @override
  void setSpeed(double speed) {}

  @override
  double get otherSpeed => 1;

  @override
  void scan(double? rate) {}

  @override
  void setRepeat(PlaybackRepeat repeat) {}

  @override
  void setOrder(PlaybackOrder order) {}

  @override
  void next() {}

  @override
  void previous() {}

  /// Lets go of the session. Idempotent.
  void dispose() {
    _session.phase.removeListener(_look);
    _$state.dispose();
  }
}
