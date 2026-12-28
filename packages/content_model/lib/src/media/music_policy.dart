import 'package:content_model/src/media/audio_details.dart';
import 'package:content_model/src/media/media_item.dart';
import 'package:content_model/src/media/media_item_kind.dart';
import 'package:meta/meta.dart';

/// What one part of a track's name is taken from; see [MusicPolicy].
enum MusicNameSource {
  /// The title tag.
  title,

  /// The performer tag.
  performer,

  /// The name of the file.
  fileName,

  /// The size of the file: the row words it.
  byteSize,

  /// Nothing is known: the row says so in its own language ("Unknown
  /// title").
  unknown,
}

/// One part of a track's name: where it comes from, and its text; the text
/// is null for the sources the presentation puts in words
/// ([MusicNameSource.byteSize], [MusicNameSource.unknown]).
typedef MusicName = ({MusicNameSource source, String? text});

/// Where a track's cover may come from, in the order it is tried.
enum MusicCoverSource {
  /// The picture inside the file.
  embedded,

  /// The picture the message carries for the file ([AudioDetails$Track.cover]
  /// or the descriptor's thumbnail).
  thumbnail,

  /// A lookup outside the chat by the track's names. The policy says only
  /// whether one may be asked: the lookup is the host's.
  lookup,
}

/// Which of a track's tags a cover lookup needs.
enum MusicLookupTags {
  /// The title or the performer.
  any,

  /// Both.
  both,
}

/// What counts as music on a platform, what a track is called, and where its
/// cover comes from.
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Marked as audio, not as a voice | audio | audio | audio | audio |
/// | Marked as a voice | voice | voice | voice | voice when its MIME type is Ogg, else audio |
/// | Not marked, by MIME type | FLAC, Ogg, Opus | any `audio/` | any `audio/` | — |
/// | Not marked, by extension | `opus` | `wav`, `opus` | `opus` | — |
/// | First name | title, file name, unknown | title, file name, unknown | title, unknown; the file name when there is no performer either | title, file name |
/// | Second name | performer, unknown | performer, size | performer | performer, unknown |
/// | Put together | two lines | two lines | "performer – title" | "performer — title" |
/// | Covers | embedded, thumbnail, lookup | embedded (first 256 KB), thumbnail, lookup | thumbnail | thumbnail |
/// | Lookup | by either tag, never for Ogg | by both tags, never for Ogg | — | — |
///
/// A platform value is a preset, never a fork: a host with another design
/// makes its own policy, or changes one part of a preset with [copyWith].
@immutable
final class MusicPolicy {
  /// A policy of the given parts.
  const MusicPolicy({
    this.mimeTypes = const {},
    this.anyAudioMimeType = false,
    this.extensions = const {},
    this.voiceMimeTypes,
    this.titleSources = const [
      MusicNameSource.title,
      MusicNameSource.fileName,
      MusicNameSource.unknown,
    ],
    this.performerSources = const [
      MusicNameSource.performer,
      MusicNameSource.unknown,
    ],
    this.fileNameBesidePerformer = true,
    this.nameSeparator,
    this.covers = const [MusicCoverSource.thumbnail],
    this.embeddedCoverBytes,
    this.lookupTags = MusicLookupTags.any,
    this.looksUpOgg = false,
  });

  /// See the table.
  static const MusicPolicy android = MusicPolicy(
    mimeTypes: {'audio/flac', 'audio/ogg', 'audio/opus', 'audio/x-opus+ogg'},
    extensions: {'opus'},
    covers: [
      MusicCoverSource.embedded,
      MusicCoverSource.thumbnail,
      MusicCoverSource.lookup,
    ],
  );

  /// See the table.
  static const MusicPolicy ios = MusicPolicy(
    anyAudioMimeType: true,
    extensions: {'wav', 'opus'},
    performerSources: [MusicNameSource.performer, MusicNameSource.byteSize],
    covers: [
      MusicCoverSource.embedded,
      MusicCoverSource.thumbnail,
      MusicCoverSource.lookup,
    ],
    embeddedCoverBytes: 256 * 1024,
    lookupTags: MusicLookupTags.both,
  );

  /// See the table.
  static const MusicPolicy desktop = MusicPolicy(
    anyAudioMimeType: true,
    extensions: {'opus'},
    performerSources: [MusicNameSource.performer],
    fileNameBesidePerformer: false,
    nameSeparator: ' – ',
  );

  /// See the table.
  static const MusicPolicy web = MusicPolicy(
    voiceMimeTypes: {'audio/ogg'},
    titleSources: [MusicNameSource.title, MusicNameSource.fileName],
    nameSeparator: ' — ',
  );

  /// The MIME types that make an unmarked file music, in lower case.
  final Set<String> mimeTypes;

  /// Whether every `audio/` MIME type makes an unmarked file music.
  final bool anyAudioMimeType;

  /// The file extensions that make an unmarked file music, in lower case and
  /// without the dot.
  final Set<String> extensions;

  /// The MIME types a recording marked as a voice message must have to be
  /// one; another is music. Null when the mark alone decides.
  final Set<String>? voiceMimeTypes;

  /// What the first name is taken from, in order; the first one the item has.
  final List<MusicNameSource> titleSources;

  /// What the second name is taken from, in order.
  final List<MusicNameSource> performerSources;

  /// Whether the file name stands for a missing title beside a performer.
  final bool fileNameBesidePerformer;

  /// What stands between the performer and the title on one line; null when
  /// a row shows them on two, the title first.
  final String? nameSeparator;

  /// Where a cover may come from, in the order tried; see [coversOf].
  final List<MusicCoverSource> covers;

  /// How much of a file's start is read for its embedded picture, or null
  /// without a limit.
  final int? embeddedCoverBytes;

  /// Which tags a lookup needs.
  final MusicLookupTags lookupTags;

  /// Whether a cover is looked up for an Ogg file, which is seldom a song.
  final bool looksUpOgg;

  /// The kind of a file: [MediaItemKind.voice], [MediaItemKind.audio], or
  /// [MediaItemKind.file] when it is not audio.
  ///
  /// [marked] is whether the sender described the file as audio, and [voice]
  /// whether as a voice message (which is audio too); without a mark its
  /// [mimeType] and [fileName] decide.
  MediaItemKind kindOf({
    bool marked = false,
    bool voice = false,
    String? mimeType,
    String? fileName,
  }) {
    final mime = mimeType?.toLowerCase() ?? '';
    if (voice) {
      return voiceMimeTypes?.contains(mime) ?? true
          ? MediaItemKind.voice
          : MediaItemKind.audio;
    }
    final music =
        marked ||
        mimeTypes.contains(mime) ||
        (anyAudioMimeType && mime.startsWith('audio/')) ||
        extensions.contains(_extension(fileName));
    return music ? MediaItemKind.audio : MediaItemKind.file;
  }

  /// The first name of [item], or null when no source of [titleSources] has
  /// one.
  MusicName? titleOf(MediaItem item) => _name(item, titleSources);

  /// The second name of [item], or null when no source of
  /// [performerSources] has one.
  MusicName? performerOf(MediaItem item) => _name(item, performerSources);

  /// Where a cover of [item] may come from, in the order to try: [covers]
  /// without a lookup the item's tags or format rule out.
  List<MusicCoverSource> coversOf(MediaItem item) => [
    for (final source in covers)
      if (source != MusicCoverSource.lookup || _looksUp(item)) source,
  ];

  MusicName? _name(MediaItem item, List<MusicNameSource> sources) {
    final descriptor = item.descriptor;
    final (title, performer) = _tags(item);
    for (final source in sources) {
      final text = switch (source) {
        MusicNameSource.title => title,
        MusicNameSource.performer => performer,
        MusicNameSource.fileName =>
          performer == null || fileNameBesidePerformer
              ? _filled(descriptor.fileName)
              : null,
        MusicNameSource.byteSize || MusicNameSource.unknown => null,
      };
      if (text != null ||
          source == MusicNameSource.unknown ||
          (source == MusicNameSource.byteSize && descriptor.byteSize != null)) {
        return (source: source, text: text);
      }
    }
    return null;
  }

  bool _looksUp(MediaItem item) {
    final MediaItem(:descriptor) = item;
    final ogg =
        descriptor.mimeType?.toLowerCase() == 'audio/ogg' ||
        _extension(descriptor.fileName) == 'ogg';
    if (ogg && !looksUpOgg) return false;
    final (title, performer) = _tags(item);
    return switch (lookupTags) {
      MusicLookupTags.any => title != null || performer != null,
      MusicLookupTags.both => title != null && performer != null,
    };
  }

  static (String?, String?) _tags(MediaItem item) => switch (item.audio) {
    AudioDetails$Track(:final title, :final performer) => (
      _filled(title),
      _filled(performer),
    ),
    _ => (null, null),
  };

  static String? _filled(String? text) =>
      text == null || text.trim().isEmpty ? null : text;

  static String? _extension(String? fileName) {
    final dot = fileName?.lastIndexOf('.') ?? -1;
    return dot < 0 ? null : fileName!.substring(dot + 1).toLowerCase();
  }

  /// This policy with some parts replaced.
  MusicPolicy copyWith({
    Set<String>? mimeTypes,
    bool? anyAudioMimeType,
    Set<String>? extensions,
    List<MusicNameSource>? titleSources,
    List<MusicNameSource>? performerSources,
    bool? fileNameBesidePerformer,
    List<MusicCoverSource>? covers,
    MusicLookupTags? lookupTags,
    bool? looksUpOgg,
  }) => MusicPolicy(
    mimeTypes: mimeTypes ?? this.mimeTypes,
    anyAudioMimeType: anyAudioMimeType ?? this.anyAudioMimeType,
    extensions: extensions ?? this.extensions,
    voiceMimeTypes: voiceMimeTypes,
    titleSources: titleSources ?? this.titleSources,
    performerSources: performerSources ?? this.performerSources,
    fileNameBesidePerformer:
        fileNameBesidePerformer ?? this.fileNameBesidePerformer,
    nameSeparator: nameSeparator,
    covers: covers ?? this.covers,
    embeddedCoverBytes: embeddedCoverBytes,
    lookupTags: lookupTags ?? this.lookupTags,
    looksUpOgg: looksUpOgg ?? this.looksUpOgg,
  );
}
