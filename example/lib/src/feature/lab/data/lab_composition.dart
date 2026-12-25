import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/app_lab.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/debug_tools_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/media_trace_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/playback_tuning_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/frame_counter_pack.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_net.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/pointer_tape.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/demo_transfers.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

/// Builds the lab and answers its part of each of the app's seams.
///
/// The one entry into the lab: the initialization calls it, once, and
/// nothing else of the app names a lab type. The switches of the
/// configuration's lab group say which tools are on.
abstract final class LabComposition {
  /// The lab of the app [dependencies] will hold; [teardowns] frees what it
  /// makes.
  ///
  /// Called before the media stack is made, which reads the tuning and the
  /// trace as it starts. The debug tools read [dependencies], [networkCut]
  /// and [serverSilent] later, once the app runs. [ownsProcess] installs the
  /// scroll lab's process-wide hooks (the pointer tape, the frame log), which
  /// a test leaves alone.
  static AppLab compose({
    required Dependencies dependencies,
    required TeardownStack teardowns,
    required bool ownsProcess,
    required DemoNetworkCut Function() networkCut,
    required ValueNotifier<bool> Function() serverSilent,
  }) {
    final config = dependencies.config.lab;
    if (config.scrollLab && ownsProcess) ScrollLab.install();
    final net = config.scrollLab ? LabNet.instance : null;
    return AppLab(
      tuning: config.scrollLab
          ? const PlaybackTuning$Lab()
          : PlaybackTuning.standard,
      trace: config.scrollLab ? const MediaTrace$Lab() : MediaTrace.none,
      debugTools: DebugTools$Lab(
        dependencies: dependencies,
        teardowns: teardowns,
        networkCut: networkCut,
        serverSilent: serverSilent,
      ),
      overlay: config.scrollLab ? (app) => ScrollLabOverlay(child: app) : null,
      onPreImeBack: config.scrollLab
          ? () => PointerTape.note(TapeSystemEvent.backPreIme)
          : null,
      // The tape's record and replay of Giphy's answers.
      giphyTransport: net == null ? null : (live) => LabNetClient(live, net),
      bundledItems: FrameCounterPack.items,
      showcaseBodies: FrameCounterPack.bodies,
      firstGifs: config.frameCounterGifs ? FrameCounterPack.source : null,
    );
  }
}
