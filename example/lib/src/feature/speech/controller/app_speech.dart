import 'dart:async';

import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/speech_models_start.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        SpeechPlaceSetting,
        SpeechSettingsController,
        SpeechSwitchSetting,
        TranscriptionRoutePolicy;
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart'
    show SpeechModels, SpeechPlace, SpokenLanguage;

/// The app's speech turned into text, as the user set it: the models on the
/// device, whether a recording is written down while it is made, and whether a
/// server may hear recordings.
///
/// The models are made when they are first asked for, so a start of the app
/// reads and fetches nothing of them. The settings are as they come until
/// [load] has read them.
final class AppSpeech {
  /// Speech over the models [start] makes; [hasServer] where the build has a
  /// server that hears recordings.
  AppSpeech({
    required StartedSpeechModels? Function() start,
    required this.hasServer,
  }) : _start = start;

  /// Whether a recording is written down while it is made.
  static const SettingDeclaration<bool> liveTextSetting = SettingDeclaration(
    namespace: 'speech_settings',
    key: 'live_text',
    codec: FlagCodec(on: 'on', off: 'off'),
    fallback: true,
  );

  /// Where recordings are heard first, in a build with a server.
  static const SettingDeclaration<SpeechPlace> placeSetting =
      SettingDeclaration(
        namespace: 'speech_settings',
        key: 'place',
        codec: EnumNameCodec(SpeechPlace.values),
        fallback: SpeechPlace.server,
      );

  /// Whether the build has a server that hears recordings.
  final bool hasServer;

  final StartedSpeechModels? Function() _start;
  late final StartedSpeechModels? _$started = _start();
  bool _$isStarted = false;
  bool _$isDisposed = false;

  final Completer<void> _$loaded = Completer();
  StoredSetting<bool>? _$liveText;
  StoredSetting<SpeechPlace>? _$place;

  final ValueNotifier<bool> _$writesLiveText = ValueNotifier(
    liveTextSetting.fallback,
  );
  late final ValueNotifier<TranscriptionRoutePolicy> _$route = ValueNotifier(
    hasServer ? _routeOf(placeSetting.fallback) : .device,
  );

  /// The models; null where none can be kept.
  SpeechModels? get models {
    if (_$isDisposed) return null;
    _$isStarted = true;
    return _$started?.models;
  }

  /// Whether a recording is written down while it is made.
  ValueListenable<bool> get liveText => _$writesLiveText;

  /// The places a recording is heard at.
  ValueListenable<TranscriptionRoutePolicy> get route => _$route;

  /// Reads the settings from [storage].
  Future<void> load(KeyValueStore storage) async {
    final (liveText, place) = await (
      liveTextSetting.load(storage),
      placeSetting.load(storage),
    ).wait;
    if (_$isDisposed) {
      liveText.dispose();
      place.dispose();
      return;
    }
    _$liveText = liveText;
    _$place = place;
    _$writesLiveText.value = liveText.value.value;
    if (hasServer) _$route.value = _routeOf(place.value.value);
    _$loaded.complete();
  }

  /// Keeps whether a recording is written down while it is made.
  Future<void> writeLiveText({required bool on}) async {
    await _$loaded.future;
    if (_$isDisposed) return;
    _$writesLiveText.value = on;
    await _$liveText?.set(on);
  }

  /// Keeps where recordings are heard.
  Future<void> hearBy(TranscriptionRoutePolicy route) async {
    await _$loaded.future;
    if (_$isDisposed || !hasServer) return;
    _$route.value = route;
    await _$place?.set(route.places.first);
  }

  /// The settings for a surface, which disposes of them, [preferred] languages
  /// first; null where there are no models.
  SpeechSettingsController? settings({
    List<SpokenLanguage> preferred = const [],
  }) => switch (models) {
    final models? => SpeechSettingsController(
      models: models,
      preferred: preferred,
      liveText: SpeechSwitchSetting(
        value: liveText,
        onChanged: (on) => unawaited(writeLiveText(on: on)),
      ),
      place: hasServer
          ? SpeechPlaceSetting(
              value: route,
              onChanged: (route) => unawaited(hearBy(route)),
            )
          : null,
    ),
    null => null,
  };

  static TranscriptionRoutePolicy _routeOf(SpeechPlace place) =>
      switch (place) {
        SpeechPlace.device => .device,
        SpeechPlace.server => .serverThenDevice,
      };

  /// Frees the models and the settings.
  void dispose() {
    if (_$isDisposed) return;
    _$isDisposed = true;
    if (_$isStarted) _$started?.dispose();
    _$liveText?.dispose();
    _$place?.dispose();
    _$writesLiveText.dispose();
    _$route.dispose();
  }
}
