import 'package:chat_ui/src/listeners/derived_value.dart';
import 'package:chat_ui/src/speech_settings/speech_language_row.dart';
import 'package:chat_ui/src/speech_settings/speech_settings_policy.dart';
import 'package:chat_ui/src/speech_settings/speech_settings_state.dart';
import 'package:chat_ui/src/transcription/transcription_route_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// A switch the host keeps.
@immutable
final class SpeechSwitchSetting {
  /// It is [value]; [onChanged] keeps another one.
  const SpeechSwitchSetting({required this.value, required this.onChanged});

  /// Whether it is on.
  final ValueListenable<bool> value;

  /// Called with what the user wants.
  final ValueChanged<bool> onChanged;
}

/// Where recordings are heard, for a host that has a server and allows it.
///
/// Giving it is the host's word that there is a choice: without it the
/// settings say nothing of a server.
@immutable
final class SpeechPlaceSetting {
  /// It is [value]; [onChanged] keeps another one: [device] or [server].
  const SpeechPlaceSetting({
    required this.value,
    required this.onChanged,
    this.device = TranscriptionRoutePolicy.device,
    this.server = TranscriptionRoutePolicy.serverThenDevice,
  });

  /// The route recordings take.
  final ValueListenable<TranscriptionRoutePolicy> value;

  /// Called with the route the user wants.
  final ValueChanged<TranscriptionRoutePolicy> onChanged;

  /// The route of "on this device".
  final TranscriptionRoutePolicy device;

  /// The route of "on a server".
  final TranscriptionRoutePolicy server;
}

/// The speech settings without a widget: what each row shows, what a press
/// does, and what goes when something is deleted.
///
/// It draws [SpeechModels] and works with any implementation, a host without
/// speech on the device needs none of its packages.
///
/// ```dart
/// final settings = SpeechSettingsController(
///   models: models,
///   liveText: SpeechSwitchSetting(value: liveText, onChanged: keepLiveText),
///   preferred: [SpokenLanguage(appLanguage)],
/// );
/// ```
///
/// Who makes it disposes of it; the models are the host's.
final class SpeechSettingsController {
  /// Settings over [models], which are asked for the newest list.
  ///
  /// [liveText] and [place] are left out where the host has no such thing.
  /// [preferred] languages are shown first. [clock] tells how far two presses
  /// are apart.
  SpeechSettingsController({
    required this.models,
    this.policy = const SpeechSettingsPolicy(),
    SpeechSwitchSetting? liveText,
    SpeechPlaceSetting? place,
    this.preferred = const [],
    Duration Function()? clock,
  }) : _liveText = liveText,
       _place = place,
       _clock = clock ?? _stopwatch() {
    _state = DerivedValue([
      models.state,
      ?liveText?.value,
      ?place?.value,
    ], _read);
    models.refresh();
  }

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// The models behind it.
  final SpeechModels models;

  /// Its rules.
  final SpeechSettingsPolicy policy;

  /// The languages shown before the others, whatever their script or region.
  final List<SpokenLanguage> preferred;

  final SpeechSwitchSetting? _liveText;
  final SpeechPlaceSetting? _place;
  final Duration Function() _clock;
  late final DerivedValue<SpeechSettingsState> _state;
  final Map<SpokenLanguage, Duration> _pressed = {};

  /// What to show.
  ValueListenable<SpeechSettingsState> get state => _state;

  /// Asks for the list of languages again.
  void refresh() => models.refresh();

  /// Takes a tap on the row of [language]: it is chosen or no longer chosen,
  /// and fetched when it is chosen and not here.
  void press(SpokenLanguage language) {
    final models = this.models.state.value;
    final model = models.modelOf(language);
    if (model == null || !_isFirst(language)) return;
    if (model.isReady || policy.choosesAbsent) {
      this.models.choose(models.toggled(language));
    }
    final isWanted =
        !policy.choosesAbsent ||
        this.models.state.value.chosen.contains(language);
    if (!model.isReady && isWanted) this.models.download(language);
  }

  /// Takes a press on the control of the row of [language].
  void act(SpokenLanguage language) {
    final model = models.state.value.modelOf(language);
    if (model == null) return;
    final action = SpeechLanguageStatus.of(model).actionBy(policy);
    if (action == null || !_isFirst(language)) return;
    switch (action) {
      case SpeechLanguageAction.pause:
        models.pause(language);
      case SpeechLanguageAction.download ||
          SpeechLanguageAction.resume ||
          SpeechLanguageAction.update ||
          SpeechLanguageAction.retry:
        models.download(language);
    }
  }

  /// Tells the language from the sound again, whatever was chosen.
  void detectLanguage() => models.choose(const []);

  /// Writes the language of [variant] in that variant.
  void pickVariant(SpokenLanguage variant) => models.pickVariant(variant);

  /// Turns writing down a recording while it is made on or off.
  void writeLiveText({required bool on}) {
    if (_liveText case final setting? when setting.value.value != on) {
      setting.onChanged(on);
    }
  }

  /// Has recordings heard at [place].
  void hearAt(SpeechPlace place) {
    final setting = _place;
    if (setting == null || place == _placeOf(setting)) return;
    setting.onChanged(switch (place) {
      SpeechPlace.device => setting.device,
      SpeechPlace.server => setting.server,
    });
  }

  /// What goes when the user deletes [language]; null when nothing of it is
  /// here.
  SpeechDeletion? deletionOf(SpokenLanguage language) {
    final models = this.models.state.value;
    final model = models.modelOf(language);
    if (model == null || !_isOnDevice(model)) return null;
    return SpeechDeletion.language(
      language,
      others: models.sharedWith(language),
    );
  }

  /// What goes when the user deletes everything; null when there is nothing.
  SpeechDeletion? deletionOfAll() {
    final models = this.models.state.value;
    final languages = [
      for (final entry in models.languages)
        if (models.modelOf(entry.language) case final model?
            when _isOnDevice(model))
          entry.language,
    ];
    return languages.isEmpty ? null : SpeechDeletion.all(languages);
  }

  /// Deletes what [deletion] says. Ask first ([SpeechSettingsPolicy]).
  void delete(SpeechDeletion deletion) {
    switch (deletion) {
      case SpeechDeletion$Language(:final language):
        models.delete(language);
      case SpeechDeletion$All():
        models.deleteAll();
    }
  }

  /// Lets go of the models.
  void dispose() => _state.dispose();

  // Whether a press on [language] is no second of a double tap.
  bool _isFirst(SpokenLanguage language) {
    final now = _clock();
    final last = _pressed[language];
    if (last != null && now - last < policy.repeatAfter) return false;
    _pressed[language] = now;
    return true;
  }

  // Whether something of [model] is kept: the whole, or a part that waits.
  static bool _isOnDevice(SpeechModel model) => switch (model.status) {
    SpeechModelStatus$Paused() => true,
    _ => model.isReady,
  };

  static SpeechPlace _placeOf(SpeechPlaceSetting setting) =>
      setting.value.value.places.firstOrNull ?? SpeechPlace.device;

  SpeechSettingsState _read() {
    final models = this.models.state.value;
    final isUnavailable = models.listing == SpeechModelsListing.unavailable;
    final hasLanguages = models.languages.isNotEmpty;
    return SpeechSettingsState(
      parts: {
        SpeechSettingsPart.privacy,
        if (isUnavailable)
          SpeechSettingsPart.unavailable
        else ...{
          if (_liveText != null) SpeechSettingsPart.liveText,
          if (hasLanguages) ...{
            SpeechSettingsPart.detection,
            SpeechSettingsPart.languages,
          },
          ...switch (models.listing) {
            SpeechModelsListing.looking when !hasLanguages => const {
              SpeechSettingsPart.looking,
            },
            SpeechModelsListing.failed => const {SpeechSettingsPart.listFailed},
            _ => const <SpeechSettingsPart>{},
          },
          if (models.models.any(_isOnDevice)) SpeechSettingsPart.deleteAll,
        },
        if (_place != null) SpeechSettingsPart.place,
      },
      languages: isUnavailable ? const [] : _rowsOf(models),
      detectsLanguage: models.detectsLanguage,
      liveText: _liveText?.value.value,
      place: switch (_place) {
        final place? => _placeOf(place),
        null => null,
      },
      mayLeaveDevice:
          _place?.value.value.places.contains(SpeechPlace.server) ?? false,
    );
  }

  List<SpeechLanguageRow> _rowsOf(SpeechModelsState models) {
    int rankOf(SpokenLanguage language) {
      final rank = preferred.indexWhere(language.isSameBase);
      return rank < 0 ? preferred.length : rank;
    }

    final byModel = {for (final model in models.models) model.id: model};
    final ranked = [
      for (final (at, entry) in models.languages.indexed)
        (rank: rankOf(entry.language), at: at, entry: entry),
    ]..sort((a, b) => a.rank != b.rank ? a.rank - b.rank : a.at - b.at);
    return [
      for (final (:entry, rank: _, at: _) in ranked)
        if (byModel[entry.modelId] case final model?)
          _rowOf(
            entry,
            model,
            isChosen: models.chosen.contains(entry.language),
          ),
    ];
  }

  SpeechLanguageRow _rowOf(
    SpeechModelLanguage entry,
    SpeechModel model, {
    required bool isChosen,
  }) {
    final status = SpeechLanguageStatus.of(model);
    return SpeechLanguageRow(
      language: entry.language,
      status: status,
      action: status.actionBy(policy),
      isHere: model.isReady,
      isChosen: isChosen,
      isDeletable: policy.deletesOne && _isOnDevice(model),
      variants: entry.variants.length > 1 ? entry.variants : const [],
      variant: entry.variant,
    );
  }
}
