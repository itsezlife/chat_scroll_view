import 'package:chat_ui/src/speech_settings/speech_settings_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// What the control of a language's row does.
enum SpeechLanguageAction {
  /// Fetches its model.
  download,

  /// Stops fetching it; what has arrived stays.
  pause,

  /// Goes on with what was paused.
  resume,

  /// Fetches the newer file.
  update,

  /// Tries again what did not arrive.
  retry,
}

/// How far the model of a language is.
///
/// | The model | The row | Its control |
/// | --- | --- | --- |
/// | not here | [absent], with its size | download |
/// | did not arrive | [failed] | retry |
/// | asked for, nothing yet | [waiting] | pause |
/// | on its way | [downloading] | pause |
/// | paused | [paused] | resume |
/// | arrived, not ready yet | [unpacking] | none |
/// | here | [ready] | none |
/// | here, and a newer one is there | [outdated] | update |
///
/// With a newer file under way the row tells of that one, while the old one
/// serves ([SpeechLanguageRow.isHere]).
@immutable
sealed class SpeechLanguageStatus {
  const SpeechLanguageStatus();

  /// Nothing of its [size] bytes is here.
  const factory SpeechLanguageStatus.absent(int size) =
      SpeechLanguageStatus$Absent;

  /// Its [size] bytes were asked for and did not arrive, or arrived broken.
  const factory SpeechLanguageStatus.failed(int size) =
      SpeechLanguageStatus$Failed;

  /// Its [size] bytes were asked for, and none is here yet.
  const factory SpeechLanguageStatus.waiting(int size) =
      SpeechLanguageStatus$Waiting;

  /// It is being fetched.
  const factory SpeechLanguageStatus.downloading(SpeechDownload download) =
      SpeechLanguageStatus$Downloading;

  /// A part of it waits for the user.
  const factory SpeechLanguageStatus.paused(SpeechDownload download) =
      SpeechLanguageStatus$Paused;

  /// It has arrived and is made ready.
  const factory SpeechLanguageStatus.unpacking() =
      SpeechLanguageStatus$Unpacking;

  /// It is here.
  const factory SpeechLanguageStatus.ready() = SpeechLanguageStatus$Ready;

  /// It is here, and there is a newer one of [size] bytes.
  const factory SpeechLanguageStatus.outdated(int size) =
      SpeechLanguageStatus$Outdated;

  /// The status of [model].
  factory SpeechLanguageStatus.of(SpeechModel model) {
    final size = model.update?.size ?? model.size;
    return switch (model.update?.status ?? model.status) {
      SpeechModelStatus$Absent(hasFailed: true) => SpeechLanguageStatus.failed(
        size,
      ),
      SpeechModelStatus$Absent() =>
        model.isReady
            ? SpeechLanguageStatus.outdated(size)
            : SpeechLanguageStatus.absent(size),
      SpeechModelStatus$Downloading(:final download)
          when download.received <= 0 =>
        SpeechLanguageStatus.waiting(size),
      SpeechModelStatus$Downloading(:final download)
          when download.received >= download.total =>
        const SpeechLanguageStatus.unpacking(),
      SpeechModelStatus$Downloading(:final download) =>
        SpeechLanguageStatus.downloading(download),
      SpeechModelStatus$Paused(:final download) => SpeechLanguageStatus.paused(
        download,
      ),
      SpeechModelStatus$Ready() => const SpeechLanguageStatus.ready(),
    };
  }

  /// What the row's control does, by [policy]; null for none.
  SpeechLanguageAction? actionBy(SpeechSettingsPolicy policy) => switch (this) {
    SpeechLanguageStatus$Absent() => SpeechLanguageAction.download,
    SpeechLanguageStatus$Failed() => SpeechLanguageAction.retry,
    SpeechLanguageStatus$Waiting() || SpeechLanguageStatus$Downloading() =>
      policy.pausesDownloads ? SpeechLanguageAction.pause : null,
    SpeechLanguageStatus$Paused() => SpeechLanguageAction.resume,
    SpeechLanguageStatus$Outdated() => SpeechLanguageAction.update,
    SpeechLanguageStatus$Unpacking() || SpeechLanguageStatus$Ready() => null,
  };
}

/// See [SpeechLanguageStatus.absent].
final class SpeechLanguageStatus$Absent extends SpeechLanguageStatus {
  /// See [SpeechLanguageStatus.absent].
  const SpeechLanguageStatus$Absent(this.size);

  /// The bytes to fetch.
  final int size;

  @override
  bool operator ==(Object other) =>
      other is SpeechLanguageStatus$Absent && other.size == size;

  @override
  int get hashCode => Object.hash(SpeechLanguageStatus$Absent, size);

  @override
  String toString() => 'SpeechLanguageStatus.absent($size)';
}

/// See [SpeechLanguageStatus.failed].
final class SpeechLanguageStatus$Failed extends SpeechLanguageStatus {
  /// See [SpeechLanguageStatus.failed].
  const SpeechLanguageStatus$Failed(this.size);

  /// The bytes to fetch.
  final int size;

  @override
  bool operator ==(Object other) =>
      other is SpeechLanguageStatus$Failed && other.size == size;

  @override
  int get hashCode => Object.hash(SpeechLanguageStatus$Failed, size);

  @override
  String toString() => 'SpeechLanguageStatus.failed($size)';
}

/// See [SpeechLanguageStatus.waiting].
final class SpeechLanguageStatus$Waiting extends SpeechLanguageStatus {
  /// See [SpeechLanguageStatus.waiting].
  const SpeechLanguageStatus$Waiting(this.size);

  /// The bytes to fetch.
  final int size;

  @override
  bool operator ==(Object other) =>
      other is SpeechLanguageStatus$Waiting && other.size == size;

  @override
  int get hashCode => Object.hash(SpeechLanguageStatus$Waiting, size);

  @override
  String toString() => 'SpeechLanguageStatus.waiting($size)';
}

/// See [SpeechLanguageStatus.downloading].
final class SpeechLanguageStatus$Downloading extends SpeechLanguageStatus {
  /// See [SpeechLanguageStatus.downloading].
  const SpeechLanguageStatus$Downloading(this.download);

  /// How far it is.
  final SpeechDownload download;

  @override
  bool operator ==(Object other) =>
      other is SpeechLanguageStatus$Downloading && other.download == download;

  @override
  int get hashCode => Object.hash(SpeechLanguageStatus$Downloading, download);

  @override
  String toString() => 'SpeechLanguageStatus.downloading($download)';
}

/// See [SpeechLanguageStatus.paused].
final class SpeechLanguageStatus$Paused extends SpeechLanguageStatus {
  /// See [SpeechLanguageStatus.paused].
  const SpeechLanguageStatus$Paused(this.download);

  /// How far it came.
  final SpeechDownload download;

  @override
  bool operator ==(Object other) =>
      other is SpeechLanguageStatus$Paused && other.download == download;

  @override
  int get hashCode => Object.hash(SpeechLanguageStatus$Paused, download);

  @override
  String toString() => 'SpeechLanguageStatus.paused($download)';
}

/// See [SpeechLanguageStatus.unpacking].
final class SpeechLanguageStatus$Unpacking extends SpeechLanguageStatus {
  /// See [SpeechLanguageStatus.unpacking].
  const SpeechLanguageStatus$Unpacking();

  @override
  bool operator ==(Object other) => other is SpeechLanguageStatus$Unpacking;

  @override
  int get hashCode => (SpeechLanguageStatus$Unpacking).hashCode;

  @override
  String toString() => 'SpeechLanguageStatus.unpacking()';
}

/// See [SpeechLanguageStatus.ready].
final class SpeechLanguageStatus$Ready extends SpeechLanguageStatus {
  /// See [SpeechLanguageStatus.ready].
  const SpeechLanguageStatus$Ready();

  @override
  bool operator ==(Object other) => other is SpeechLanguageStatus$Ready;

  @override
  int get hashCode => (SpeechLanguageStatus$Ready).hashCode;

  @override
  String toString() => 'SpeechLanguageStatus.ready()';
}

/// See [SpeechLanguageStatus.outdated].
final class SpeechLanguageStatus$Outdated extends SpeechLanguageStatus {
  /// See [SpeechLanguageStatus.outdated].
  const SpeechLanguageStatus$Outdated(this.size);

  /// The bytes of the newer file.
  final int size;

  @override
  bool operator ==(Object other) =>
      other is SpeechLanguageStatus$Outdated && other.size == size;

  @override
  int get hashCode => Object.hash(SpeechLanguageStatus$Outdated, size);

  @override
  String toString() => 'SpeechLanguageStatus.outdated($size)';
}

/// A language of the speech settings.
@immutable
final class SpeechLanguageRow {
  /// Creates a row.
  const SpeechLanguageRow({
    required this.language,
    required this.status,
    this.action,
    this.isHere = false,
    this.isChosen = false,
    this.isDeletable = false,
    this.variants = const [],
    this.variant,
  });

  /// The language.
  final SpokenLanguage language;

  /// How far its model is.
  final SpeechLanguageStatus status;

  /// What the row's control does; null for no control.
  final SpeechLanguageAction? action;

  /// Whether speech in it can be written down now.
  final bool isHere;

  /// Whether the user chose to speak it.
  final bool isChosen;

  /// Whether it can be deleted.
  final bool isDeletable;

  /// The ways it can be written; empty when there is only one.
  final List<SpokenLanguage> variants;

  /// The one of [variants] it is written in.
  final SpokenLanguage? variant;

  @override
  bool operator ==(Object other) =>
      other is SpeechLanguageRow &&
      other.language == language &&
      other.status == status &&
      other.action == action &&
      other.isHere == isHere &&
      other.isChosen == isChosen &&
      other.isDeletable == isDeletable &&
      listEquals(other.variants, variants) &&
      other.variant == variant;

  @override
  int get hashCode => Object.hash(
    language,
    status,
    action,
    isHere,
    isChosen,
    isDeletable,
    Object.hashAll(variants),
    variant,
  );

  @override
  String toString() =>
      'SpeechLanguageRow($language, $status, ${action?.name}, '
      'here: $isHere, chosen: $isChosen)';
}
