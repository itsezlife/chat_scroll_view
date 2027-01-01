import 'package:chat_ui/chat_ui.dart' show ChatRecordDesk;
import 'package:flutter/foundation.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_opus/mpx_opus.dart';

/// The recorder of this device: its microphone, its camera and the codec.
///
/// The only place of the app that knows what records; the chats have the
/// session's contract.
final class DeviceRecorder {
  /// The recorder, whose microphone is [layer]'s where the app has one.
  ///
  /// With [isSilent] it opens no microphone and records silence: for a check
  /// on a device whose user is not to be asked.
  const DeviceRecorder({SoundDeviceLayer? layer, this.isSilent = false})
    : _layer = layer;

  final SoundDeviceLayer? _layer;

  /// Whether what is recorded is silence.
  final bool isSilent;

  static bool get _hasCamera =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS => true,
        _ => false,
      };

  /// What this device records: nothing without a microphone's reader, a round
  /// video where there is a camera for it.
  Set<RecordKind> get kinds => _hand() == null
      ? const {}
      : {RecordKind.voice, if (_hasCamera) RecordKind.round};

  static SoundPlatform get _platform => switch (defaultTargetPlatform) {
    _ when kIsWeb => SoundPlatform.web,
    TargetPlatform.android => SoundPlatform.android,
    TargetPlatform.iOS => SoundPlatform.ios,
    _ => SoundPlatform.desktop,
  };

  /// How this app records on [platform]: the preset, with the words of a
  /// dictation that is let go put into the field everywhere. The desktop's
  /// preset throws them away.
  static RecordSessionPolicy policyOf(SoundPlatform platform) {
    final policy = RecordSessionPolicy.of(platform);
    return policy.copyWith(speech: policy.speech.copyWith(keepsText: true));
  }

  PcmCaptureHand? _hand() => isSilent
      ? const PlatformCaptureHand(isSilent: true)
      : WebCaptureHand.create() ??
            PlatformCaptureHand.create() ??
            switch (_layer) {
              final layer? => SoundDeviceCaptureHand(layer),
              null => null,
            };

  /// Makes the session; see `RecordSessionOf`.
  RecordSession session({
    required SoundArbiter arbiter,
    required ChatRecordDesk desk,
    required RecordTakeStore takes,
    required RoundCameraMemory camera,
    required RecordPreviewEngine? previewPlayer,
    required PlaybackLifecycleSource lifecycle,
    required String Function(RecordKind kind) createPath,
    required Future<void> Function() startSound,
    required RecordSpeech? speech,
  }) {
    final hand = _hand();
    if (hand == null) {
      throw StateError('Nothing records on $defaultTargetPlatform.');
    }
    final policy = VoiceRecordPolicy.of(_platform);
    final claim = SoundPolicies.of(_platform).arbitration.dictation;
    return CaptureRecordSession(
      voice: CodecVoiceRecorder(
        hand: hand,
        codec: LibopusCodec(),
        arbiter: arbiter,
        policy: policy,
      ),
      speech: speech,
      dictation: DictationRecorder(
        hand: hand,
        arbiter: arbiter,
        readClaim: () => claim,
        policy: policy,
      ),
      round: _hasCamera
          ? RoundTakeRecorder(
              recorder: const PlatformRoundVideoRecorder(),
              arbiter: arbiter,
              transcoder: const PlatformTranscoder(),
              camera: camera,
            )
          : null,
      preview: switch (previewPlayer) {
        final engine? => RecordPreviewPlayer(engine: engine, arbiter: arbiter),
        null => null,
      },
      store: takes,
      sender: desk,
      rules: desk.rules,
      policy: policyOf(_platform),
      createPath: createPath,
      lifecycle: lifecycle,
      startSound: startSound,
    );
  }
}
