import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/debug_tools_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/media_trace_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/playback_tuning_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/frame_counter_pack.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_net.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/network_cut.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/pointer_tape.dart';
import 'package:chat_scroll_view_example/src/feature/lab/model/lab_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:mpx_player/mpx_player.dart' show PlayerDiagnostics;

/// Builds the lab and answers its part of each of the app's seams.
///
/// The one entry into the lab: the initialization calls it, once, and
/// nothing else of the app names a lab type. The switches of the
/// configuration's lab group say which tools are on.
abstract final class LabComposition {
  /// The lab of a build configured with [config]; [teardowns] frees what it
  /// makes.
  ///
  /// Called before the media stack is made, which reads the tuning and the
  /// trace as it starts. The debug tools read [app] later, once it runs.
  /// [ownsProcess] installs the scroll lab's process-wide hooks (the pointer
  /// tape, the frame log), which a test leaves alone.
  static AppLab compose({
    required LabConfig config,
    required LabDependencies Function() app,
    required TeardownStack teardowns,
    required bool ownsProcess,
  }) {
    if (config.scrollLab && ownsProcess) ScrollLab.install();
    // How the players report and which levels come, in the device's log.
    if (config.debugTools && ownsProcess) PlayerDiagnostics.enabled = true;
    final net = config.scrollLab ? LabNet.instance : null;
    final networkCut = teardowns.own(NetworkCut(), (cut) => cut.dispose());
    return AppLab(
      tuning: config.scrollLab
          ? const PlaybackTuning$Lab()
          : PlaybackTuning.standard,
      trace: config.scrollLab ? const MediaTrace$Lab() : MediaTrace.none,
      debugTools: DebugTools$Lab(
        app: app,
        networkCut: networkCut,
        teardowns: teardowns,
      ),
      overlay: config.scrollLab ? (app) => ScrollLabOverlay(child: app) : null,
      onPreImeBack: config.scrollLab
          ? () => PointerTape.note(TapeSystemEvent.backPreIme)
          : null,
      // The tape's record and replay of Giphy's answers.
      giphyTransport: net == null ? null : (live) => LabNetClient(live, net),
      deviceNetwork: networkCut.over,
      uploadMiddleware: networkCut.middleware,
      bundledItems: FrameCounterPack.items,
      showcaseBodies: FrameCounterPack.bodies,
      firstGifs: config.frameCounterGifs ? FrameCounterPack.source : null,
    );
  }
}
