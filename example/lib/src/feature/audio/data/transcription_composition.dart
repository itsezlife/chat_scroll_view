import 'dart:async';

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_transcription.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/clip_recogniser_deepgram.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/kept_transcripts.dart';
import 'package:chat_ui/chat_ui.dart' show TranscriptionRoutePolicy;
import 'package:content_model/content_model.dart'
    show ContentKey, KeyValueStore;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:http/http.dart' as http;
import 'package:mpx_core/mpx_core.dart' show ClipFile, ClipRecogniser;

/// Makes the recogniser on a server a build is configured with, freed with
/// `teardowns`; null for none.
typedef ServerSpeechStarter =
    ClipRecogniser? Function(AppConfig config, TeardownStack teardowns);

/// The transcripts of voices and round videos.
abstract final class TranscriptionComposition {
  /// The service over [AppConfig.speechKey], or null without a key.
  static ClipRecogniser? server(AppConfig config, TeardownStack teardowns) =>
      config.speechKey.isEmpty
      ? null
      : teardowns.own<ClipRecogniser$Deepgram>(
          ClipRecogniser$Deepgram(key: config.speechKey, client: http.Client()),
          (recogniser) => recogniser.close(),
        );

  /// Composes the transcripts of the files [lend] gives, those of [account]
  /// kept in [storage]. [device] hears them, and [server] where [route] says
  /// so: without a [route] none leaves the device.
  ///
  /// Nothing is awaited: what was kept is read behind the first frame, started
  /// through [start], or with the first chat that asks for it.
  static AppTranscription compose({
    required TeardownStack teardowns,
    required StartWork start,
    required KeyValueStore storage,
    required AccountCacheOwner account,
    required ClipRecogniser device,
    required ClipRecogniser? server,
    required Future<ClipFile> Function(ContentKey key) lend,
    ValueListenable<TranscriptionRoutePolicy>? route,
  }) {
    final kept = KeptTranscripts(storage: storage, account: account);
    unawaited(start('the kept transcripts', kept.load, afterFirstFrame: true));
    return teardowns.own(
      AppTranscription(
        device: device,
        server: server,
        route: route,
        store: kept,
        lend: lend,
      ),
      (transcription) => transcription.dispose(),
    );
  }
}
