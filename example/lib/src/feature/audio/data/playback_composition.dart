import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/hint_counts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/message_sound_files.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/once_settings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/opened_content_report.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/spent_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_ui/chat_ui.dart'
    show ChatPlaybackStore, FloatingMediaPlacesStore;
import 'package:content_model/content_model.dart'
    show CachedChatId, KeyValueStore, UserId;
import 'package:mpx_core/mpx_core.dart' show SoundArbiter, TrackedTransfers;
import 'package:mpx_player/mpx_player.dart';

/// The app's player and what stands over it.
abstract final class PlaybackComposition {
  /// Composes the player over [ports]' engines, whose files are [library]'s,
  /// under the app's one [arbiter].
  ///
  /// Nothing of it is awaited: what it remembers is read from [storage]
  /// behind the first frame, and an engine is made with the first play.
  /// [files] is where the messages' are read; [transfers] lend what must be
  /// here whole before it plays, and [hints] counts the hints shown.
  /// [mark] has the device's copy of the account say what [self], the user,
  /// opened and when, by the server's clock that [now] reckons, and [report],
  /// owned here, tells the server. What was played once
  /// is kept for [account] by the ids of [serverIdOf]. [l10n] says what the system's own controls show.
  static AppPlayback compose({
    required TeardownStack teardowns,
    required StartWork start,
    required KeyValueStore storage,
    required SoundPorts ports,
    required SoundArbiter arbiter,
    required DeviceLibrary library,
    required TrackedTransfers? transfers,
    required AccountCacheOwner account,
    required HintCounts hints,
    required UserId? Function() self,
    required MarkContentOpened mark,
    required OpenedContentReport report,
    required AppLocalizations Function() l10n,
    int? Function(CachedChatId chat, int message)? serverIdOf,
    DateTime Function() now = DateTime.now,
    MessageSoundFiles? files,
  }) {
    final memory = ChatPlaybackStore(namespace: 'playback');
    final places = FloatingMediaPlacesStore(namespace: 'floating_media');
    final spent = SpentContent(account: account);
    final onceSettings = OnceSettings();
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
        spent: spent,
        onceSettings: onceSettings,
        serverIdOf: serverIdOf,
        isReported: (chat, message) => !report.waits(chat, message),
        hints: hints,
        self: self,
        mark: mark,
        now: now,
        report: report,
        surface: () => ports.systemControls?.call(l10n()),
        words: () => ChromeStringsL10n.of(l10n()).player!,
        know: files?.know,
        transfers: transfers,
        device: ports.viewOnceDevice,
      ),
      (playback) => playback.dispose(),
    );
    unawaited(start('the playback memory', () => memory.load(storage)));
    unawaited(start('the spent content', () => spent.load(storage)));
    unawaited(
      start('the view once settings', () => onceSettings.load(storage)),
    );
    unawaited(start('the hint counts', () => hints.load(storage)));
    unawaited(start('the floating places', () => places.load(storage)));
    unawaited(start('what was opened', report.load));
    return playback;
  }
}
