import 'dart:async';
import 'dart:developer' as dev;

import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/recording_speech.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/hint_counts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/last_round_camera.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/page_recordings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/record_takes.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/take_player.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/recorded_files.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeCues, ChromeMoment;
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart' show PlayerBackends;
import 'package:uuid/uuid.dart';

/// The app's recorder.
abstract final class RecordingComposition {
  static const Uuid _uuid = Uuid();

  // How long the tone of a raised start sounds: the microphone opens after
  // it, or it would be in the recording.
  static const Duration _raisedTone = Duration(milliseconds: 250);

  /// Composes the recorder of [ports] under the app's one [arbiter], a take
  /// heard through [backends].
  ///
  /// Nothing of it is awaited, and nothing of it touches the microphone or
  /// the camera before the first recording: what is remembered is read from
  /// [storage] and the folder of the files is asked for behind the first
  /// frame. [cues] is the door the tone of a raised start goes through,
  /// [pages] takes the recordings a web page holds, and [hints] counts the
  /// hints shown. [speech] writes down what is said. [onMade] is given the recorder once a chat needs it.
  static AppRecording compose({
    required TeardownStack teardowns,
    required StartWork start,
    required KeyValueStore storage,
    required SoundPorts ports,
    required SoundArbiter arbiter,
    required PlayerBackends backends,
    required ChromeCues cues,
    required PageRecordings pages,
    required HintCounts hints,
    required PlaybackLifecycleSource lifecycle,
    required RecordingSpeech speech,
    void Function(RecordSession session)? onMade,
  }) {
    final recorderOf = ports.recorderOf;
    final kinds = recorderOf == null ? const <RecordKind>{} : ports.recordKinds;
    final takes = RecordTakes(
      storage: storage,
      hasFile: (path) async => await ports.recordingSize(path) > 0,
      outliveRun: $recordingsLast,
    );
    String? folder;
    final recording = teardowns.ownAsync(
      AppRecording(
        platform: ports.platform,
        kinds: kinds,
        make: (desk, speech) => recorderOf!(
          arbiter: arbiter,
          desk: desk,
          takes: takes,
          camera: LastRoundCamera(storage),
          previewPlayer: TakePlayer.over(backends, kinds),
          lifecycle: lifecycle,
          createPath: (kind) => $recordingPath(
            folder,
            '${_uuid.v4()}.${switch (kind) {
              RecordKind.voice => 'ogg',
              RecordKind.round => 'mp4',
            }}',
          ),
          startSound: () {
            cues.raise(ChromeMoment.recordRaised);
            return Future<void>.delayed(_raisedTone);
          },
          speech: speech,
        ),
        sizeOf: ports.recordingSize,
        pages: pages,
        hints: hints,
        speech: speech,
        onMade: onMade,
      ),
      (recording) => recording.dispose(),
      what: 'the recorder',
    );
    unawaited(
      start('the recordings folder', () async {
        try {
          folder = await $recordingsFolder();
        } on Exception catch (error, stackTrace) {
          dev.log(
            'The recordings are kept in the temporary folder',
            name: 'recording',
            error: error,
            stackTrace: stackTrace,
          );
        }
      }),
    );
    return recording;
  }
}
