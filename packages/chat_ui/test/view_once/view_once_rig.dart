/// A view-once controller over fakes, for its tests and the skin's.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart' show FakeSoundArbiter, FakeSoundHandle;
import 'package:mpx_player/testing.dart';

/// The controller of [policy] and everything it asks. An item's message says
/// ten seconds; its file is `length` long.
final class ViewOnceRig {
  ViewOnceRig({
    this.policy = ViewOncePolicy.android,
    ContentOpenedPolicy opened = ContentOpenedPolicy.android,
    bool autoPrepare = true,
    bool autoFirstFrame = true,
    ViewOnceHintStore? hints,
    ValueListenable<MediaPlaybackLevel?>? level,
    Duration length = const Duration(seconds: 10),
    DateTime Function() now = DateTime.now,
  }) : backend = FakePlayerBackend(
         autoPrepare: autoPrepare,
         autoFirstFrame: autoFirstFrame,
         duration: length,
         videoSize: const Size(240, 240),
       ) {
    once = ViewOnceController(
      backend: backend,
      arbiter: arbiter,
      policy: policy,
      opened: ContentOpened(
        policy: opened,
        mark: (chat, ids, at) async => marked.addAll(ids),
        report: report,
      ),
      onSpent: spent.add,
      device: device,
      hints: hints,
      level: level,
      now: now,
      onCounting: (_, countdown) => counting.add(countdown),
    );
  }

  final ViewOncePolicy policy;
  final FakePlayerBackend backend;
  final FakeSoundArbiter arbiter = FakeSoundArbiter();
  final FakeViewOnceDevice device = FakeViewOnceDevice();
  final FakeContentOpenedReport report = FakeContentOpenedReport();
  final List<int> marked = [];
  final List<ViewOnceRequest> spent = [];
  final List<MediaCountdown> counting = [];
  late final ViewOnceController once;

  FakePlayerEngine get engine => backend.created.last;
  FakeSoundHandle get sound => arbiter.last;

  ViewOncePhase? get phase => switch (once.value) {
    ViewOnceState$Shown(:final phase) => phase,
    _ => null,
  };

  ViewOnceEnd? get end => switch (once.value) {
    ViewOnceState$Leaving(:final end) => end,
    _ => null,
  };

  /// An item that is seen once: a voice message, a round video by [isRound],
  /// or what [kind] says. One of [lifetime] has [countdown] left of it.
  static ViewOnceRequest request({
    bool isRound = false,
    ViewOnceKind? kind,
    bool isIncoming = true,
    bool isPersonal = true,
    bool isOwnChat = false,
    int message = 1,
    Waveform? waveform,
    String timeLabel = '',
    MediaLifetime lifetime = MediaLifetime.once,
    MediaCountdown? countdown,
  }) {
    const duration = Duration(seconds: 10);
    final id = 'once-$message';
    final item = switch (kind ??
        (isRound ? ViewOnceKind.round : ViewOnceKind.voice)) {
      ViewOnceKind.voice => MediaItemFixtures.voice(
        id: id,
        duration: duration,
        waveform: waveform,
        lifetime: lifetime,
      ),
      ViewOnceKind.round => MediaItemFixtures.round(
        id: id,
        duration: duration,
        lifetime: lifetime,
      ),
      ViewOnceKind.photo => MediaItemFixtures.photo(id: id, lifetime: lifetime),
      ViewOnceKind.video => MediaItemFixtures.video(
        id: id,
        duration: duration,
        lifetime: lifetime,
      ),
    };
    return ViewOnceRequest(
      entry: ChatPlaybackEntry(
        chat: const CachedChatId('7:chat'),
        messageId: message,
        item: item,
        isIncoming: isIncoming,
      ),
      peerName: 'Ada',
      timeLabel: timeLabel,
      isPersonal: isPersonal,
      isOwnChat: isOwnChat,
      countdown: countdown,
    );
  }
}
