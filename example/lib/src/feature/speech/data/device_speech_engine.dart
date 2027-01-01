import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech.dart';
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

/// [DeviceSpeech] over the media set's engine, the models it ships with and the
/// recogniser over both.
final class DeviceSpeech$Engine implements DeviceSpeech {
  /// Composes it; nothing is opened, read or fetched before [start].
  ///
  /// Models are kept in [storage], without which there are none. They come from
  /// [source], the public repository unless given. [codec] reads voices and
  /// [sounds] every other file.
  DeviceSpeech$Engine({
    required SpeechEngineMaker engine,
    required SpeechModelStorage? storage,
    required IDeviceSignals signals,
    required ValueListenable<NetworkClass> network,
    required Listenable memoryWarning,
    required List<SpokenLanguage> Function() candidates,
    required OggOpusCodec codec,
    required ClipSounds sounds,
    SpeechModelSource? source,
  }) : _storage = storage,
       _signals = signals,
       _network = network,
       _candidates = candidates,
       _codec = codec,
       _sounds = sounds,
       _source = source {
    _engine = engine(
      discard: (file) async => _$store?.discard(file),
      isHot: _isHot,
      memoryWarning: memoryWarning,
    );
    signals.thermal.addListener(_readHeat);
    _readHeat();
  }

  /// The one of this device, its models in the folder [place] of [folder]; in a
  /// browser in a cache of that name.
  factory DeviceSpeech$Engine.platform({
    required SoundPlatform platform,
    required String? folder,
    required IDeviceSignals signals,
    required ValueListenable<NetworkClass> network,
    required Listenable memoryWarning,
    required List<SpokenLanguage> Function() candidates,
  }) => DeviceSpeech$Engine(
    engine: ({required discard, required isHot, required memoryWarning}) =>
        SpeechEngine(
          policy: SpeechEnginePolicy.of(platform),
          discard: discard,
          isHot: isHot,
          memoryWarning: memoryWarning,
          onError: _log,
        ),
    storage: switch (folder) {
      final folder? => SpeechModelStorage('$folder/$place'),
      null when kIsWeb => SpeechModelStorage(place),
      null => null,
    },
    signals: signals,
    network: network,
    memoryWarning: memoryWarning,
    candidates: candidates,
    codec: LibopusCodec(),
    sounds: PlatformClipSounds(),
  );

  /// What the models' folder is called, and their cache in a browser.
  ///
  /// The Android backup rules and the Apple runners leave it out of the
  /// device's backups by this name: the files can be fetched again.
  static const String place = 'speech-models';

  final SpeechModelStorage? _storage;
  final IDeviceSignals _signals;
  final ValueListenable<NetworkClass> _network;
  final List<SpokenLanguage> Function() _candidates;
  final OggOpusCodec _codec;
  final ClipSounds _sounds;
  final SpeechModelSource? _source;

  late final SpeechEngine _engine;
  final ValueNotifier<bool> _isHot = ValueNotifier(false);
  final ValueNotifier<SpeechModels?> _models = ValueNotifier(null);
  late final _LateRecogniser _recogniser = _LateRecogniser(start);

  SpeechModelStore? _$store;
  DeviceClipRecogniser? _$heard;
  Future<void>? _$started;
  Future<void>? _$disposed;

  @override
  ClipRecogniser get recogniser => _recogniser;

  @override
  ValueListenable<SpeechModels?> get models => _models;

  @override
  Future<void> start() => _$started ??= _start();

  Future<void> _start() async {
    final storage = _storage;
    if (storage == null || _$disposed != null) return _recogniser.miss();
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
    final store = _$store = SpeechModelStore(
      storage: storage,
      source: _source,
      engineVersion: version,
      conditions: () =>
          conditionsOf(_network.value, savesPower: _signals.powerSaving.value),
      onError: _log,
    );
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
  }

  void _readHeat() => _isHot.value =
      _signals.thermal.value.index >= ThermalStatus.serious.index;

  /// What downloads nobody asked for go by.
  static SpeechFetchConditions conditionsOf(
    NetworkClass network, {
    required bool savesPower,
  }) => SpeechFetchConditions(
    network: switch (network) {
      NetworkClass.none => SpeechNetwork.none,
      NetworkClass.unmetered => SpeechNetwork.unmetered,
      NetworkClass.metered => SpeechNetwork.metered,
      NetworkClass.roaming => SpeechNetwork.roaming,
    },
    isSavingPower: savesPower,
  );

  static void _log(Object error, StackTrace stackTrace) =>
      l.w('Speech on the device: $error', stackTrace);

  @override
  Future<void> dispose() => _$disposed ??= _dispose();

  Future<void> _dispose() async {
    _signals.thermal.removeListener(_readHeat);
    _recogniser.miss();
    await _$heard?.dispose();
    await _engine.dispose();
    _$store?.dispose();
    _recogniser.dispose();
    _models.dispose();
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
