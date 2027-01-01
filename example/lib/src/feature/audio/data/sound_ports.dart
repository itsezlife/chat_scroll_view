import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/device_recorder.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/view_once_device_platform.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/ear_volume_android.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/player_engines.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/quiet_modes_system.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/recorded_files.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/system_tones_android.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/tone_files.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_ui/chat_ui.dart'
    show ChatRecordDesk, ViewOnceDevice, ViewOnceDevice$None;
import 'package:content_model/content_model.dart' show QuietModes;
import 'package:flutter/foundation.dart'
    show ValueChanged, defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart' show TargetPlatform;
import 'package:mpx_capture/mpx_capture.dart' show RoundCameraMemory;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_cues/mpx_cues.dart';
import 'package:mpx_library/mpx_library.dart' show FileIntake, PlatformIntake;
import 'package:mpx_player/mpx_player.dart';

/// Makes the players under [arbiter] of what [library] says where it is.
typedef PlayerEnginesOf =
    PlayerBackends Function({
      required DeviceLibrary library,
      required SoundArbiter arbiter,
    });

/// Makes the app's one recorder under [arbiter].
///
/// [desk] is asked by it and takes what it records, [takes] keeps what waits.
/// A take is heard with [previewPlayer]; null hears none. [lifecycle]
/// says when the app is out of sight. [createPath] names
/// the file of each recording, and [startSound] is the tone of one the raised
/// phone starts. What is said is written down with [speech], if there is one.
typedef RecordSessionOf =
    RecordSession Function({
      required SoundArbiter arbiter,
      required ChatRecordDesk desk,
      required RecordTakeStore takes,
      required RoundCameraMemory camera,
      required RecordPreviewEngine? previewPlayer,
      required PlaybackLifecycleSource lifecycle,
      required String Function(RecordKind kind) createPath,
      required Future<void> Function() startSound,
      required RecordSpeech? speech,
    });

/// The platform's side of the app's sound, which a test replaces with fakes.
final class SoundPorts {
  /// The parts given; what is made of them owns them.
  const SoundPorts({
    required this.platform,
    required this.hands,
    required this.samples,
    required this.hapticsOf,
    this.hasTouch = true,
    this.enginesOf,
    this.systemControls,
    this.layer,
    this.recordKinds = const {},
    this.recorderOf,
    this.recordingSize = $recordingSize,
    this.viewOnceDevice = const ViewOnceDevice$None(),
    this.systemTones = const SystemTones.none(),
    this.toneFiles = ToneFiles.none,
    this.fileIntake = PlatformIntake.fileIntake,
    this.quietModes,
    this.openEar = _noEar,
    this.volumeKeysAtEar,
    this.volumeKeys,
  });

  /// This device's. With [recordsSilence] it opens no microphone and a voice
  /// is silence: for a check whose user is not to be asked.
  factory SoundPorts.device({bool recordsSilence = false}) {
    // One output layer for everything where the app has one (Windows, Linux):
    // a second would open the device twice.
    final desktop = DesktopSoundHands.open();
    final recorder = DeviceRecorder(
      layer: desktop?.layer,
      isSilent: recordsSilence,
    );
    return SoundPorts(
      platform: switch (defaultTargetPlatform) {
        _ when kIsWeb => SoundPlatform.web,
        TargetPlatform.android => SoundPlatform.android,
        TargetPlatform.iOS => SoundPlatform.ios,
        _ => SoundPlatform.desktop,
      },
      hands: desktop ?? VideoSound.hands(),
      samples: PlatformSampleHands.forPlatform(layer: desktop?.layer),
      hapticsOf: (arbiter) =>
          PlatformHapticPlayer.forPlatform(arbiter: arbiter),
      hasTouch: switch (defaultTargetPlatform) {
        TargetPlatform.android || TargetPlatform.iOS => true,
        _ => false,
      },
      enginesOf: ({required library, required arbiter}) => $playerEngines(
        library: library,
        arbiter: arbiter,
        layer: desktop?.layer,
      ),
      systemControls: (l10n) =>
          WebNowPlayingSurface.inBrowser() ??
          AndroidNowPlayingSurface.open(look: _androidLook(l10n)) ??
          AppleNowPlayingSurface.open() ??
          WindowsNowPlayingSurface.open() ??
          LinuxNowPlayingSurface.open(
            LinuxNowPlayingApp(
              identity: l10n.appTitle,
              desktopEntry: 'dev.itsezlife.chat',
              // Nothing here brings the window to the front.
              canRaise: false,
            ),
          ),
      layer: desktop?.layer,
      recordKinds: recorder.kinds,
      recorderOf: recorder.session,
      viewOnceDevice: ViewOnceDevice$Platform(),
      systemTones: switch (defaultTargetPlatform) {
        TargetPlatform.android when !kIsWeb => const SystemTones$Android(),
        _ => const SystemTones.none(),
      },
      toneFiles: $toneFiles,
      quietModes: switch (defaultTargetPlatform) {
        TargetPlatform.macOS when !kIsWeb => QuietModes$System(),
        _ => null,
      },
      openEar: PlatformEarSensors.detector,
      volumeKeysAtEar: switch (defaultTargetPlatform) {
        TargetPlatform.android when !kIsWeb => EarVolume$Android.set,
        _ => null,
      },
      volumeKeys: switch (defaultTargetPlatform) {
        TargetPlatform.android when !kIsWeb => KeyboardVolumeKeys(),
        _ => null,
      },
    );
  }

  static AndroidNowPlayingLook _androidLook(AppLocalizations l10n) =>
      AndroidNowPlayingLook(
        words: AndroidNowPlayingWords(
          channel: l10n.nowPlayingChannel,
          play: l10n.playerControlPlay,
          pause: l10n.playerControlPause,
          stop: l10n.nowPlayingStop,
          previous: l10n.playerControlPrevious,
          next: l10n.playerControlNext,
          back: l10n.nowPlayingBack,
          forward: l10n.nowPlayingForward,
          shuffle: l10n.playerControlShuffled,
          repeat: l10n.nowPlayingRepeat,
        ),
      );

  /// Whose rules the arbiter and the samples follow.
  final SoundPlatform platform;

  /// What the one arbiter works through.
  final SoundHands hands;

  /// What plays the samples; null where nothing can.
  final SampleHands? samples;

  /// Makes what is felt, still where the arbiter says the microphone records.
  final HapticPlayer Function(SoundArbiter arbiter) hapticsOf;

  /// Whether the user has a finger or a pen to point with.
  final bool hasTouch;

  /// Makes the players of the chat's voices, music and round videos; null
  /// where nothing plays.
  final PlayerEnginesOf? enginesOf;

  /// The system's own controls of what the app plays, in the words given; null
  /// where there are none.
  final NowPlayingSurface? Function(AppLocalizations l10n)? systemControls;

  /// The app's one sound device layer (Windows, Linux); null where the
  /// platform mixes.
  final SoundDeviceLayer? layer;

  /// What this device records.
  final Set<RecordKind> recordKinds;

  /// Makes the recorder of voices and round videos; null where nothing
  /// records.
  final RecordSessionOf? recorderOf;

  /// How many bytes the recording at a path has; 0 for none.
  final Future<int> Function(String path) recordingSize;

  /// What this device does while an item played once is open: keeps it out of
  /// screenshots, tells of a recording of the screen. The default does
  /// nothing.
  final ViewOnceDevice viewOnceDevice;

  /// Whether the app plays the sounds of the notifications the system draws
  /// for it: a desktop's play no file of the user's and know no volume, and a
  /// browser's are silent.
  bool get playsNotices => switch (platform) {
    SoundPlatform.desktop || SoundPlatform.web => samples != null,
    SoundPlatform.android || SoundPlatform.ios => false,
  };

  /// The device's own notification tones.
  final SystemTones systemTones;

  /// Opens the files of the tones the user added.
  final ToneFiles Function() toneFiles;

  /// The system's file dialog, a tone to add picked through it.
  final Future<FileIntake> Function() fileIntake;

  /// What the device asks apps to be quiet for; null where it does not
  /// tell.
  final QuietModes? quietModes;

  /// Opens what tells that the phone is at the ear; null without an earpiece.
  /// Asked once, by the arbiter's composition.
  final RaiseDetector? Function() openEar;

  static RaiseDetector? _noEar() => null;

  /// Has the volume keys change how loud the earpiece is, or the loudspeaker
  /// again; null where the system does it by itself.
  final ValueChanged<bool>? volumeKeysAtEar;

  /// The presses of the volume keys; null where an app gets none.
  final PlaybackVolumeKeys? volumeKeys;
}
