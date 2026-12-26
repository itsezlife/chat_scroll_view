import 'package:content_model/src/diagnostics/chat_diagnostics.dart';
import 'package:content_model/src/diagnostics/chat_event.dart';
import 'package:content_model/src/notifications/notice_sound.dart';
import 'package:content_model/src/notifications/tone_rules.dart';
import 'package:listen/listen.dart';
import 'package:meta/meta.dart';

/// Where a tone comes from.
enum NoticeToneOrigin {
  /// It ships with the app.
  builtIn,

  /// The user added it; it is kept with their account and can be removed.
  account,

  /// It is one of the device's own.
  system,
}

/// One tone the user can choose.
@immutable
final class NoticeTone {
  /// The tone [id], shown as [title].
  const NoticeTone({
    required this.id,
    required this.title,
    required this.origin,
  });

  /// Its key, what [NoticeSound.tone] names.
  final NoticeToneId id;

  /// What it is called.
  final String title;

  /// Where it comes from.
  final NoticeToneOrigin origin;

  @override
  bool operator ==(Object other) =>
      other is NoticeTone &&
      other.id == id &&
      other.title == title &&
      other.origin == origin;

  @override
  int get hashCode => Object.hash(id, title, origin);

  @override
  String toString() => 'NoticeTone($id, ${origin.name})';
}

/// The file of a tone, as far as it is on this device.
@immutable
sealed class ToneFile {
  const ToneFile._();

  /// It can be played from [uri].
  const factory ToneFile.ready(Uri uri) = ToneFile$Ready;

  /// The tone is known, its file is not on the device yet.
  const factory ToneFile.pending() = ToneFile$Pending;

  /// There is no such tone.
  const factory ToneFile.missing() = ToneFile$Missing;
}

/// See [ToneFile.ready].
final class ToneFile$Ready extends ToneFile {
  /// It can be played from [uri].
  const ToneFile$Ready(this.uri) : super._();

  /// Where it is.
  final Uri uri;

  @override
  bool operator ==(Object other) => other is ToneFile$Ready && other.uri == uri;

  @override
  int get hashCode => Object.hash(ToneFile$Ready, uri);

  @override
  String toString() => 'ToneFile.ready';
}

/// See [ToneFile.pending].
final class ToneFile$Pending extends ToneFile {
  /// The file is not on the device yet.
  const ToneFile$Pending() : super._();

  @override
  bool operator ==(Object other) => other is ToneFile$Pending;

  @override
  int get hashCode => (ToneFile$Pending).hashCode;

  @override
  String toString() => 'ToneFile.pending';
}

/// See [ToneFile.missing].
final class ToneFile$Missing extends ToneFile {
  /// There is no such tone.
  const ToneFile$Missing() : super._();

  @override
  bool operator ==(Object other) => other is ToneFile$Missing;

  @override
  int get hashCode => (ToneFile$Missing).hashCode;

  @override
  String toString() => 'ToneFile.missing';
}

/// What came of adding a tone.
@immutable
sealed class ToneAddition {
  const ToneAddition._();

  /// It is in the catalogue as [tone].
  const factory ToneAddition.added(NoticeTone tone) = ToneAddition$Added;

  /// It was not taken, for [reason]; the catalogue is as it was.
  const factory ToneAddition.refused(ToneRefusal reason) = ToneAddition$Refused;
}

/// See [ToneAddition.added].
final class ToneAddition$Added extends ToneAddition {
  /// It is in the catalogue as [tone].
  const ToneAddition$Added(this.tone) : super._();

  /// The new tone.
  final NoticeTone tone;

  @override
  bool operator ==(Object other) =>
      other is ToneAddition$Added && other.tone == tone;

  @override
  int get hashCode => Object.hash(ToneAddition$Added, tone);

  @override
  String toString() => 'ToneAddition.added($tone)';
}

/// See [ToneAddition.refused].
final class ToneAddition$Refused extends ToneAddition {
  /// It was not taken, for [reason].
  const ToneAddition$Refused(this.reason) : super._();

  /// Why.
  final ToneRefusal reason;

  @override
  bool operator ==(Object other) =>
      other is ToneAddition$Refused && other.reason == reason;

  @override
  int get hashCode => Object.hash(ToneAddition$Refused, reason);

  @override
  String toString() => 'ToneAddition.refused(${reason.name})';
}

/// Diagnostics operations of what a [ToneCatalog] could not do for who asked;
/// the asker says so to the user, or goes on without. Warnings, with the error;
/// a tone's name is never in the fields.
enum ToneCatalogOp implements DiagnosticOp {
  /// The tones could not be brought up to date.
  loadFailed,

  /// The file of a tone could not be asked for: the default plays, or in a
  /// picker nothing.
  resolveFailed,

  /// A file could not be picked or read.
  pickFailed,

  /// A file could not be made a tone.
  addFailed,

  /// A tone could not be removed.
  removeFailed;

  /// Tells that it happened, with [error].
  void report(Object error, StackTrace stackTrace) =>
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.media,
        this,
        error: error,
        stackTrace: stackTrace,
      );
}

/// The seam over the tones the user can choose from.
///
/// The host owns the files, the account's list and its upload. A method that
/// cannot reach what it needs throws, and changes nothing.
abstract interface class ToneCatalog {
  /// What a file must be to be added; [add] holds to it, and a picker asks it
  /// first.
  ToneRules get rules;

  /// The tones known now, in the order they are shown; empty before the
  /// first [load]. A list once given never changes, and the listeners are
  /// told of a new one only.
  ValueListenable<List<NoticeTone>> get tones;

  /// Brings [tones] up to date. The ones known stay when it throws.
  Future<void> load();

  /// The file of [id], answered without waiting for a download: asking for a
  /// [ToneFile.pending] one starts bringing it.
  Future<ToneFile> resolve(NoticeToneId id);

  /// Makes a tone of [candidate] when [rules] take it. By the time it
  /// completes with [ToneAddition.added], the tone is among [tones].
  Future<ToneAddition> add(ToneCandidate candidate);

  /// Removes a tone of [NoticeToneOrigin.account]; any other id is left
  /// alone.
  Future<void> remove(NoticeToneId id);
}
