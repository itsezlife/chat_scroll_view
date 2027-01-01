import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// What is told of a speech model that is on its way.
enum RecordDownloadForm {
  /// Nothing: the field comes with the first word.
  hidden,

  /// How many megabytes of how many.
  megabytes,

  /// The share, in whole percent.
  percent,
}

/// What opens the languages of what is written down.
enum RecordLanguageEntry {
  /// A chip over the field that names the language. Its menu also has the
  /// choice of none, and the settings.
  chip,

  /// A hold on the field. Nothing names the language, and the menu has the
  /// languages alone.
  hold,
}

/// What a platform shows of a recording or a dictation that is written down,
/// beside the words themselves. Whether anything is written down at all is the
/// session's `RecordSpeechPolicy`.
///
/// A plain value to start from: replace a part with [copyWith].
///
/// | | Android | iOS | Desktop | Web |
/// | --- | --- | --- | --- | --- |
/// | [download] | megabytes | percent | hidden | megabytes |
/// | [language] | chip | hold | chip | chip |
/// | [offersSettings] | yes | no | yes | yes |
/// | [sendsWhileListening] | yes | yes | yes | yes |
/// | [tellsNoWords] | yes | no | yes | yes |
/// | [tellsFailure] | yes | no | no | no |
@immutable
final class RecordLiveTextPolicy extends Equatable {
  /// Creates a policy; the defaults are Android's.
  const RecordLiveTextPolicy({
    this.download = RecordDownloadForm.megabytes,
    this.language = RecordLanguageEntry.chip,
    this.offersSettings = true,
    this.sendsWhileListening = true,
    this.tellsNoWords = true,
    this.tellsFailure = true,
    this.settingsAfter = const Duration(milliseconds: 300),
  });

  /// The preset of [platform].
  static RecordLiveTextPolicy of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop => desktop,
    SoundPlatform.web => web,
  };

  /// Android's.
  static const RecordLiveTextPolicy android = RecordLiveTextPolicy();

  /// iOS's.
  static const RecordLiveTextPolicy ios = RecordLiveTextPolicy(
    download: RecordDownloadForm.percent,
    language: RecordLanguageEntry.hold,
    offersSettings: false,
    tellsNoWords: false,
    tellsFailure: false,
  );

  /// The desktop's.
  static const RecordLiveTextPolicy desktop = RecordLiveTextPolicy(
    download: RecordDownloadForm.hidden,
    tellsFailure: false,
  );

  /// The browser's.
  static const RecordLiveTextPolicy web = RecordLiveTextPolicy(
    tellsFailure: false,
  );

  /// What is told of a model on its way, until there are words.
  final RecordDownloadForm download;

  /// What opens the languages.
  final RecordLanguageEntry language;

  /// Whether the settings of speech are offered, where the host has them
  /// (`ChatRecordController.onSpeechSettings`).
  final bool offersSettings;

  /// Whether the words of a voice message can be sent before it is paused.
  final bool sendsWhileListening;

  /// Whether a recording without a word says so; else the field goes.
  final bool tellsNoWords;

  /// Whether a recogniser that gave up before the first word says why; else
  /// the field goes, and the recording goes on without it.
  final bool tellsFailure;

  /// How long after a recording was paused for them the settings open.
  final Duration settingsAfter;

  /// A copy with the given values replaced.
  RecordLiveTextPolicy copyWith({
    RecordDownloadForm? download,
    RecordLanguageEntry? language,
    bool? offersSettings,
    bool? sendsWhileListening,
    bool? tellsNoWords,
    bool? tellsFailure,
    Duration? settingsAfter,
  }) => RecordLiveTextPolicy(
    download: download ?? this.download,
    language: language ?? this.language,
    offersSettings: offersSettings ?? this.offersSettings,
    sendsWhileListening: sendsWhileListening ?? this.sendsWhileListening,
    tellsNoWords: tellsNoWords ?? this.tellsNoWords,
    tellsFailure: tellsFailure ?? this.tellsFailure,
    settingsAfter: settingsAfter ?? this.settingsAfter,
  );

  @override
  List<Object?> get props => [
    download,
    language,
    offersSettings,
    sendsWhileListening,
    tellsNoWords,
    tellsFailure,
    settingsAfter,
  ];
}
