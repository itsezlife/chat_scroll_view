import 'package:meta/meta.dart';

/// Why an audio file cannot become a tone.
enum ToneRefusal {
  /// It is of a type that is not taken.
  wrongType,

  /// It has too many bytes.
  tooLarge,

  /// It sounds for too long, or for how long cannot be told.
  tooLong,

  /// The user has as many tones of their own as they may.
  tooMany,
}

/// An audio file that may become a tone: one the user picked, or one that
/// came in a message.
@immutable
final class ToneCandidate {
  /// The [file], called [name], of [bytes] bytes, [length] long.
  ///
  /// [mimeType] is what the file came with, if anything; without one that
  /// says something, the end of [name] tells.
  const ToneCandidate({
    required this.file,
    required this.name,
    required this.bytes,
    required this.length,
    this.mimeType,
  });

  /// Where the file is.
  final Uri file;

  /// The file's name, with its extension. The tone is called by it.
  final String name;

  /// How many bytes it has.
  final int bytes;

  /// How long it sounds, or null when that cannot be read.
  final Duration? length;

  /// The MIME type it came with, or null.
  final String? mimeType;

  /// The file's type in one spelling, whichever of its names it came with, or
  /// null when it is not known.
  String? get type => _ToneType.of(mimeType, name);

  @override
  bool operator ==(Object other) =>
      other is ToneCandidate &&
      other.file == file &&
      other.name == name &&
      other.bytes == bytes &&
      other.length == length &&
      other.mimeType == mimeType;

  @override
  int get hashCode => Object.hash(file, name, bytes, length, mimeType);

  @override
  String toString() => 'ToneCandidate($type, $bytes bytes, $length)';
}

/// What an audio file must be to become a tone: the one check, whether the
/// file is picked for it or saved from a message.
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | [mimeTypes] | MP3, Ogg, M4A | MP3 | MP3 | none |
/// | [maxBytes] | 100 KB | 100 KB | 100 KB | — |
/// | [maxLength] | 5 s | 5 s | 5 s | — |
/// | [maxCount] | none | 100 | 100 | 0 |
///
/// A host whose server gives the limits makes its own with [copyWith].
@immutable
final class ToneRules {
  /// Rules of these limits.
  const ToneRules({
    this.mimeTypes = const {'audio/mpeg'},
    this.maxBytes = 100 * 1024,
    this.maxLength = const Duration(seconds: 5),
    this.maxCount = 100,
  });

  /// Android's.
  static const ToneRules android = ToneRules(
    mimeTypes: {'audio/mpeg', 'audio/ogg', 'audio/mp4'},
    maxCount: null,
  );

  /// iOS's.
  static const ToneRules ios = ToneRules();

  /// The desktop's.
  static const ToneRules desktop = ToneRules();

  /// A browser's: the user has no tones of their own.
  static const ToneRules web = ToneRules(mimeTypes: {}, maxCount: 0);

  /// The types taken, each by any of its names.
  final Set<String> mimeTypes;

  /// The most bytes a file may have.
  final int maxBytes;

  /// The longest a file may sound.
  final Duration maxLength;

  /// The most tones of their own the user may have, or null for no limit.
  final int? maxCount;

  /// Whether any file can pass at all. Where none can, adding is not offered.
  bool get takesAny => mimeTypes.isNotEmpty && maxCount != 0;

  /// Why [candidate] cannot become a tone for a user who has [saved] of their
  /// own, or null when it can. The first of type, size, length and count that
  /// is wrong is the reason.
  ToneRefusal? check(ToneCandidate candidate, {required int saved}) {
    final type = candidate.type;
    if (type == null || !mimeTypes.map(_ToneType.canonical).contains(type)) {
      return ToneRefusal.wrongType;
    }
    if (candidate.bytes > maxBytes) return ToneRefusal.tooLarge;
    final length = candidate.length;
    if (length == null || length <= Duration.zero || length > maxLength) {
      return ToneRefusal.tooLong;
    }
    if (maxCount case final most? when saved >= most) {
      return ToneRefusal.tooMany;
    }
    return null;
  }

  /// These rules with the given values replaced; [maxCount] is given as a
  /// function, so that no limit can be told from one left alone.
  ToneRules copyWith({
    Set<String>? mimeTypes,
    int? maxBytes,
    Duration? maxLength,
    int? Function()? maxCount,
  }) => ToneRules(
    mimeTypes: mimeTypes ?? this.mimeTypes,
    maxBytes: maxBytes ?? this.maxBytes,
    maxLength: maxLength ?? this.maxLength,
    maxCount: maxCount == null ? this.maxCount : maxCount(),
  );

  @override
  bool operator ==(Object other) =>
      other is ToneRules &&
      other.mimeTypes.length == mimeTypes.length &&
      other.mimeTypes.containsAll(mimeTypes) &&
      other.maxBytes == maxBytes &&
      other.maxLength == maxLength &&
      other.maxCount == maxCount;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(mimeTypes),
    maxBytes,
    maxLength,
    maxCount,
  );
}

/// The one name of an audio type that goes by several.
abstract final class _ToneType {
  static const Map<String, String> _names = {
    'audio/mp3': 'audio/mpeg',
    'audio/mpeg3': 'audio/mpeg',
    'audio/x-mp3': 'audio/mpeg',
    'audio/x-mpeg-3': 'audio/mpeg',
    'application/ogg': 'audio/ogg',
    'audio/opus': 'audio/ogg',
    'audio/m4a': 'audio/mp4',
    'audio/x-m4a': 'audio/mp4',
    'audio/x-wav': 'audio/wav',
    'audio/wave': 'audio/wav',
  };

  static const Map<String, String> _extensions = {
    'mp3': 'audio/mpeg',
    'ogg': 'audio/ogg',
    'oga': 'audio/ogg',
    'opus': 'audio/ogg',
    'm4a': 'audio/mp4',
    'wav': 'audio/wav',
  };

  /// The type of a file that came as [mimeType] and is called [name].
  static String? of(String? mimeType, String name) {
    final given = canonical(mimeType ?? '');
    if (given.isNotEmpty && given != 'application/octet-stream') return given;
    final dot = name.lastIndexOf('.');
    return dot < 0 ? null : _extensions[name.substring(dot + 1).toLowerCase()];
  }

  /// [mimeType] by its one name, without parameters.
  static String canonical(String mimeType) {
    final bare = mimeType.split(';').first.trim().toLowerCase();
    return _names[bare] ?? bare;
  }
}
