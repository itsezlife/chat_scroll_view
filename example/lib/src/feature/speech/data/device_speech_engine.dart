import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/speech_models_start.dart';
import 'package:flutter/foundation.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart' show IDeviceSignals, NetworkClass, ThermalStatus;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_opus/mpx_opus.dart' show LibopusCodec;
import 'package:mpx_player/mpx_player.dart' show PlatformClipSounds;
import 'package:mpx_speech/mpx_speech.dart';
import 'package:tinyasr/tinyasr.dart' show TinyasrAvailable, TinyasrUnavailable;

/// Makes the engine of [DeviceSpeech$Engine] over what it goes by.
typedef SpeechEngineMaker =
    SpeechEngine Function({
      required Future<void> Function(SpeechModelData file) discard,
      required ValueListenable<bool> isHot,
      required Listenable memoryWarning,
    });

/// [DeviceSpeech] over the media set's engine, the app's models and the two
/// recognisers over both, of recordings and of who speaks now.
final class DeviceSpeech$Engine implements DeviceSpeech {
  /// Composes it; nothing is opened, read or fetched before [start].
  ///
  /// [models] makes the models in [folder] once the engine said which it reads;
  /// where it makes none, nothing is heard. [codec] reads voices and [sounds]
  /// every other file. Live speech follows the rules of [livePolicy].
  DeviceSpeech$Engine({
    required SpeechEngineMaker engine,
    required SpeechModelsStarter models,
    required String? folder,
    required IDeviceSignals signals,
    required ValueListenable<NetworkClass> network,
    required Listenable memoryWarning,
    required List<SpokenLanguage> Function() candidates,
    required LiveSpeechPolicy livePolicy,
    required LastHeardLanguage lastHeard,
    required ValueGetter<bool> isKeyboardUp,
    required OggOpusCodec codec,
    required ClipSounds sounds,
  }) : _startModels = models,
       _folder = folder,
       _signals = signals,
       _network = network,
       _candidates = candidates,
       _livePolicy = livePolicy,
       _lastHeard = lastHeard,
       _isKeyboardUp = isKeyboardUp,
       _codec = codec,
       _sounds = sounds {
    _engine = engine(
      discard: (file) async => _$store?.discard(file),
      isHot: _isHot,
      memoryWarning: memoryWarning,
    );
    signals.thermal.addListener(_readHeat);
    _readHeat();
  }

  /// The one of this device, its models those of [SpeechModelsStart.platform].
  factory DeviceSpeech$Engine.platform({
    required SoundPlatform platform,
    required String? folder,
    required IDeviceSignals signals,
    required ValueListenable<NetworkClass> network,
    required Listenable memoryWarning,
    required List<SpokenLanguage> Function() candidates,
    required LastHeardLanguage lastHeard,
    required ValueGetter<bool> isKeyboardUp,
  }) => DeviceSpeech$Engine(
    engine: ({required discard, required isHot, required memoryWarning}) =>
        SpeechEngine(
          policy: SpeechEnginePolicy.of(platform),
          discard: discard,
          isHot: isHot,
          memoryWarning: memoryWarning,
          onError: _log,
        ),
    models: SpeechModelsStart.platform,
    folder: folder,
    signals: signals,
    network: network,
    memoryWarning: memoryWarning,
    candidates: candidates,
    livePolicy: LiveSpeechPolicy.of(platform),
    lastHeard: lastHeard,
    isKeyboardUp: isKeyboardUp,
    codec: LibopusCodec(),
    sounds: PlatformClipSounds(),
  );

  final SpeechModelsStarter _startModels;
  final String? _folder;
  final IDeviceSignals _signals;
  final ValueListenable<NetworkClass> _network;
  final List<SpokenLanguage> Function() _candidates;
  final LiveSpeechPolicy _livePolicy;
  final LastHeardLanguage _lastHeard;
  final ValueGetter<bool> _isKeyboardUp;
  final OggOpusCodec _codec;
  final ClipSounds _sounds;

  late final SpeechEngine _engine;
  final ValueNotifier<bool> _isHot = ValueNotifier(false);
  final ValueNotifier<SpeechModels?> _models = ValueNotifier(null);
  final ValueNotifier<RecordRecogniser?> _live = ValueNotifier(null);
  late final _LateRecogniser _recogniser = _LateRecogniser(start);

  SpeechModelStore? _$store;
  DeviceClipRecogniser? _$heard;
  Future<void>? _$started;
  Future<void>? _$disposed;

  @override
  ClipRecogniser get recogniser => _recogniser;

  @override
  ValueListenable<RecordRecogniser?> get live => _live;

  @override
  ValueListenable<SpeechModels?> get models => _models;

  @override
  Future<void> start() => _$started ??= _start();

  Future<void> _start() async {
    if (_$disposed != null) return;
    final int version;
    try {
      switch (await _engine.checkAvailability()) {
        case TinyasrAvailable(version: final found):
          version = found;
        case TinyasrUnavailable(:final reason):
          l.i('No speech is written down on this device: $reason');
          version = 0;
      }
    } on Object {
      _recogniser.miss();
      rethrow;
    }
    if (_$disposed != null) return;
    final store = _$store = _startModels(
      folder: _folder,
      engineVersion: version,
      conditions: () => SpeechModelsStart.conditionsOf(
        _network.value,
        isSavingPower: _signals.powerSaving.value,
      ),
    );
    if (store == null) return _recogniser.miss();
    _recogniser.meet(
      _$heard = DeviceClipRecogniser(
        engine: _engine,
        models: store,
        codec: _codec,
        sounds: _sounds,
        candidates: _candidates,
        onError: _log,
      ),
    );
    _models.value = store;
    if (version == 0) return;
    _live.value = DeviceRecordRecogniser(
      engine: _engine,
      models: store,
      policy: _livePolicy,
      lastHeard: _lastHeard,
      isKeyboardUp: _isKeyboardUp,
    );
  }

  void _readHeat() => _isHot.value =
      _signals.thermal.value.index >= ThermalStatus.serious.index;

  static void _log(Object error, StackTrace stackTrace) =>
      l.w('Speech on the device: $error', stackTrace);

  @override
  Future<void> dispose() => _$disposed ??= _dispose();

  Future<void> _dispose() async {
    _signals.thermal.removeListener(_readHeat);
    _live.value = null;
    _recogniser.miss();
    await _$heard?.dispose();
    await _engine.dispose();
    _$store?.dispose();
    _recogniser.dispose();
    _models.dispose();
    _live.dispose();
    _isHot.dispose();
  }
}

/// A recogniser that is there before the one that does the work.
final class _LateRecogniser extends ChangeNotifier implements ClipRecogniser {
  /// Asks [_start] for the one that does the work when something is to be heard
  /// before it came.
  _LateRecogniser(this._start);

  final Future<void> Function() _start;
  final Completer<void> _known = Completer();
  ClipRecogniser? _$heard;

  /// The work is [heard]'s from now on.
  void meet(ClipRecogniser heard) {
    _$heard = heard;
    heard.refusals.addListener(notifyListeners);
    _tell();
  }

  /// None comes, or the one that came is gone.
  void miss() {
    _$heard?.refusals.removeListener(notifyListeners);
    _$heard = null;
    _tell();
  }

  void _tell() {
    if (!_known.isCompleted) _known.complete();
    notifyListeners();
  }

  @override
  Listenable get refusals => this;

  @override
  SpeechFailure? refusalOf(SpokenClip clip) => switch (_$heard) {
    final heard? => heard.refusalOf(clip),
    null when _known.isCompleted => const SpeechFailure.unavailable(),
    // Not known yet: on most devices it will be there.
    null => null,
  };

  @override
  Stream<ClipHearing> hear(SpokenClip clip, {SpokenLanguage? language}) {
    if (_$heard case final heard?) return heard.hear(clip, language: language);
    StreamSubscription<ClipHearing>? heard;
    var isLetGo = false;
    late final StreamController<ClipHearing> out;
    return (out = StreamController(
      onListen: () async {
        out.add(const ClipHearing.waiting());
        _start().ignore();
        await _known.future;
        if (isLetGo) return;
        switch (_$heard) {
          case final found?:
            heard = found
                .hear(clip, language: language)
                .listen(out.add, onError: out.addError, onDone: out.close);
          case null:
            out.add(const ClipHearing.failed(SpeechFailure.unavailable()));
            await out.close();
        }
      },
      onCancel: () {
        isLetGo = true;
        return heard?.cancel();
      },
    )).stream;
  }
}
