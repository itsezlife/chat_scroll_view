import 'package:chat_ui/src/speech_settings/speech_language_row.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// A part of the speech settings, in the order they stand.
enum SpeechSettingsPart {
  /// Where speech stays, with the way to the privacy text.
  privacy,

  /// Writing a recording down while it is made.
  liveText,

  /// The device or a server.
  place,

  /// Telling the language from the sound.
  detection,

  /// The languages.
  languages,

  /// There is no list of languages yet.
  looking,

  /// The list did not arrive.
  listFailed,

  /// Speech cannot be written down on this device.
  unavailable,

  /// Deleting every language.
  deleteAll,
}

/// What the speech settings show.
@immutable
final class SpeechSettingsState {
  /// Creates a state.
  const SpeechSettingsState({
    required this.parts,
    this.languages = const [],
    this.detectsLanguage = true,
    this.liveText,
    this.place,
    this.mayLeaveDevice = false,
  });

  /// What there is to show.
  final Set<SpeechSettingsPart> parts;

  /// The languages, in the order they are shown.
  final List<SpeechLanguageRow> languages;

  /// Whether the language is told from the sound, since none is chosen.
  final bool detectsLanguage;

  /// Whether a recording is written down while it is made; null where the host
  /// has no such thing.
  final bool? liveText;

  /// Where a recording is heard first; null where there is no choice.
  final SpeechPlace? place;

  /// Whether a server may hear a recording, first or after the device.
  final bool mayLeaveDevice;

  /// Whether there is something to delete.
  bool get canDeleteAll => parts.contains(SpeechSettingsPart.deleteAll);

  @override
  bool operator ==(Object other) =>
      other is SpeechSettingsState &&
      setEquals(other.parts, parts) &&
      listEquals(other.languages, languages) &&
      other.detectsLanguage == detectsLanguage &&
      other.liveText == liveText &&
      other.place == place &&
      other.mayLeaveDevice == mayLeaveDevice;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(parts),
    Object.hashAll(languages),
    detectsLanguage,
    liveText,
    place,
    mayLeaveDevice,
  );

  @override
  String toString() =>
      'SpeechSettingsState(${parts.map((part) => part.name).join(', ')}, '
      '$languages)';
}

/// What is deleted, once the user has said yes.
@immutable
sealed class SpeechDeletion {
  const SpeechDeletion();

  /// The model of [language], and with it [others]: one file serves them all.
  const factory SpeechDeletion.language(
    SpokenLanguage language, {
    List<SpokenLanguage> others,
  }) = SpeechDeletion$Language;

  /// Every model, those of [languages].
  const factory SpeechDeletion.all(List<SpokenLanguage> languages) =
      SpeechDeletion$All;
}

/// See [SpeechDeletion.language].
final class SpeechDeletion$Language extends SpeechDeletion {
  /// See [SpeechDeletion.language].
  const SpeechDeletion$Language(this.language, {this.others = const []});

  /// The language the user deletes.
  final SpokenLanguage language;

  /// The languages that go with it.
  final List<SpokenLanguage> others;

  @override
  bool operator ==(Object other) =>
      other is SpeechDeletion$Language &&
      other.language == language &&
      listEquals(other.others, others);

  @override
  int get hashCode => Object.hash(language, Object.hashAll(others));

  @override
  String toString() => 'SpeechDeletion.language($language, others: $others)';
}

/// See [SpeechDeletion.all].
final class SpeechDeletion$All extends SpeechDeletion {
  /// See [SpeechDeletion.all].
  const SpeechDeletion$All(this.languages);

  /// The languages that go.
  final List<SpokenLanguage> languages;

  @override
  bool operator ==(Object other) =>
      other is SpeechDeletion$All && listEquals(other.languages, languages);

  @override
  int get hashCode =>
      Object.hash(SpeechDeletion$All, Object.hashAll(languages));

  @override
  String toString() => 'SpeechDeletion.all($languages)';
}
