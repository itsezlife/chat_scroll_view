import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/device_recorder.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/view_once_device_platform.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/player_engines.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/recorded_files.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_ui/chat_ui.dart'
    show ChatRecordDesk, ViewOnceDevice, ViewOnceDevice$None;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart' show TargetPlatform;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_cues/mpx_cues.dart';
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
/// phone starts.
typedef RecordSessionOf =
    RecordSession Function({
      required SoundArbiter arbiter,
      required ChatRecordDesk desk,
      required RecordTakeStore takes,
      required RecordPreviewEngine? previewPlayer,
      required PlaybackLifecycleSource lifecycle,
      required String Function(RecordKind kind) createPath,
      required Future<void> Function() startSound,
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
}
