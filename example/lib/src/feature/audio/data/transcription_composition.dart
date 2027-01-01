import 'dart:async';

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_transcription.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/kept_transcripts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser_deepgram.dart';
import 'package:chat_ui/chat_ui.dart' show TranscriptionRoutePolicy;
import 'package:content_model/content_model.dart'
    show ContentKey, KeyValueStore;
import 'package:flutter/foundation.dart' show Uint8List, ValueListenable;
import 'package:http/http.dart' as http;

/// Makes the recogniser a build is configured with; null for none.
typedef SpeechRecogniserStarter = SpeechRecogniser? Function(AppConfig config);

/// The transcripts of voices and round videos.
abstract final class TranscriptionComposition {
  /// The recogniser over [AppConfig.speechKey], or null without a key:
  /// nothing is transcribed then.
  static SpeechRecogniser? recogniser(AppConfig config) =>
      config.speechKey.isEmpty
      ? null
      : SpeechRecogniser$Deepgram(key: config.speechKey, client: http.Client());

  /// Composes the transcripts [recogniser] hears in the files [read] gives,
  /// those of [account] kept in [storage], where the user's [route] lets a
  /// server hear them.
  ///
  /// Nothing is awaited: what was kept is read behind the first frame,
  /// started through [start]; without a [recogniser] it is not read.
  static AppTranscription compose({
    required TeardownStack teardowns,
    required StartWork start,
    required KeyValueStore storage,
    required AccountCacheOwner account,
    required SpeechRecogniser? recogniser,
    required Future<Uint8List?> Function(ContentKey key) read,
    required ValueListenable<TranscriptionRoutePolicy> route,
  }) {
    final kept = KeptTranscripts(storage: storage, account: account);
    if (recogniser != null) {
      unawaited(start('the kept transcripts', kept.load));
    }
    return teardowns.own(
      AppTranscription(
        recogniser: recogniser,
        kept: kept,
        read: read,
        route: route,
      ),
      (transcription) => transcription.dispose(),
    );
  }
}
