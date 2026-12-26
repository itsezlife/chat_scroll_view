import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/floating_places.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/message_sound_files.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/opened_content_report.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/playback_memory.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sent_recordings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:content_model/content_model.dart' show KeyValueStore, UserId;
import 'package:mpx_core/mpx_core.dart' show SoundArbiter, TrackedTransfers;
import 'package:mpx_player/mpx_player.dart';

/// The app's player and what stands over it.
abstract final class PlaybackComposition {
  /// Composes the player over [ports]' engines, whose files are [library]'s,
  /// under the app's one [arbiter].
  ///
  /// Nothing of it is awaited: what it remembers is read from [storage]
  /// behind the first frame, and an engine is made with the first play.
  /// [sent] is what is known of the user's own recordings, and [files] where
  /// the messages' are read; [transfers] lend what must be here whole before
  /// it plays.
  /// [mark] has the device's copy of the account say what [self], the user,
  /// opened, and [report], owned here, tells the server. [l10n] says
  /// what the system's own controls show.
  static AppPlayback compose({
    required TeardownStack teardowns,
    required StartWork start,
    required KeyValueStore storage,
    required SoundPorts ports,
    required SoundArbiter arbiter,
    required DeviceLibrary library,
    required TrackedTransfers? transfers,
    required UserId? Function() self,
    required MarkContentOpened mark,
    required OpenedContentReport report,
    required AppLocalizations Function() l10n,
    SentRecordings? sent,
    MessageSoundFiles? files,
  }) {
    final memory = PlaybackMemory();
    final places = FloatingPlaces();
    teardowns.own(report, (report) => report.dispose());
    final playback = teardowns.own(
      AppPlayback(
        platform: ports.platform,
        hasTouch: ports.hasTouch,
        arbiter: arbiter,
        backends:
            ports.enginesOf?.call(library: library, arbiter: arbiter) ??
            const PlayerBackends(table: PlayerEngineTable([]), backends: {}),
        memory: memory,
        places: places,
        self: self,
        mark: mark,
        report: report,
        surface: () => ports.systemControls?.call(l10n().appTitle),
        words: () => ChromeStringsL10n.of(l10n()).player!,
        sent: sent,
        know: files?.know,
        transfers: transfers,
        device: ports.viewOnceDevice,
      ),
      (playback) => playback.dispose(),
    );
    unawaited(start('the playback memory', () => memory.load(storage)));
    unawaited(start('the spent content', () => playback.spent.load(storage)));
    unawaited(start('the floating places', () => places.load(storage)));
    unawaited(start('what was opened', report.load));
    return playback;
  }
}
