import 'dart:typed_data';

import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// What an **attach item** is, as the intake classified it.
///
/// Classification is the intake's: the picker never sniffs bytes. "Send as
/// file" overrides the kind at send (the send plan reads it), not here.
enum AttachKind {
  /// A still image.
  photo,

  /// A video with sound.
  video,

  /// A GIF or a silent looping video. Never grouped with other items.
  animation,

  /// A music or voice file.
  audio,

  /// Any other file, or media picked to go as a document
  /// ([AttachItem.asFile]).
  file;

  /// Whether this kind is drawn as media (photo, video, animation) rather
  /// than as a document row.
  bool get isMedia => switch (this) {
    photo || video || animation => true,
    audio || file => false,
  };
}

/// The stable identity of an **attach item** within one open of the picker.
///
/// A nominal string so it is never mixed with a library asset id or a path:
/// the same library asset picked twice is one id, but its id is not the
/// asset id by contract (a source chooses how it derives one).
extension type const AttachItemId(String value) implements String {}

/// Where an **attach item** comes from, by plain values.
///
/// The model takes no media package, so a source names its origin by the
/// value the host's media layer can resolve again: a library asset id, a
/// file path, a web blob handle, or a local key's stable form for media the
/// picker captured or the composer received by paste.
@immutable
sealed class AttachSource {
  const AttachSource._();

  /// An asset of the device media library, by its library id.
  const factory AttachSource.library(String assetId) = AttachSource$Library;

  /// A file on disk, by its path.
  const factory AttachSource.file(String path) = AttachSource$File;

  /// A browser blob, by the handle the web intake gave it.
  const factory AttachSource.blob(String handle) = AttachSource$Blob;

  /// Media the picker's camera captured, by its local key's stable form.
  const factory AttachSource.captured(String localKey) = AttachSource$Captured;

  /// Media pasted into the composer, by its local key's stable form.
  const factory AttachSource.pasted(String localKey) = AttachSource$Pasted;
}

/// [AttachSource.library].
final class AttachSource$Library extends AttachSource {
  /// An asset of the device library.
  const AttachSource$Library(this.assetId) : super._();

  /// The library's id of the asset.
  final String assetId;

  @override
  bool operator ==(Object other) =>
      other is AttachSource$Library && other.assetId == assetId;

  @override
  int get hashCode => Object.hash(AttachSource$Library, assetId);

  @override
  String toString() => 'AttachSource.library($assetId)';
}

/// [AttachSource.file].
final class AttachSource$File extends AttachSource {
  /// A file on disk.
  const AttachSource$File(this.path) : super._();

  /// The file's path.
  final String path;

  @override
  bool operator ==(Object other) =>
      other is AttachSource$File && other.path == path;

  @override
  int get hashCode => Object.hash(AttachSource$File, path);

  @override
  String toString() => 'AttachSource.file($path)';
}

/// [AttachSource.blob].
final class AttachSource$Blob extends AttachSource {
  /// A browser blob.
  const AttachSource$Blob(this.handle) : super._();

  /// The handle the web intake gave the blob.
  final String handle;

  @override
  bool operator ==(Object other) =>
      other is AttachSource$Blob && other.handle == handle;

  @override
  int get hashCode => Object.hash(AttachSource$Blob, handle);

  @override
  String toString() => 'AttachSource.blob($handle)';
}

/// [AttachSource.captured].
final class AttachSource$Captured extends AttachSource {
  /// Captured media.
  const AttachSource$Captured(this.localKey) : super._();

  /// The stable form of the captured media's local key.
  final String localKey;

  @override
  bool operator ==(Object other) =>
      other is AttachSource$Captured && other.localKey == localKey;

  @override
  int get hashCode => Object.hash(AttachSource$Captured, localKey);

  @override
  String toString() => 'AttachSource.captured($localKey)';
}

/// [AttachSource.pasted].
final class AttachSource$Pasted extends AttachSource {
  /// Pasted media.
  const AttachSource$Pasted(this.localKey) : super._();

  /// The stable form of the pasted media's local key.
  final String localKey;

  @override
  bool operator ==(Object other) =>
      other is AttachSource$Pasted && other.localKey == localKey;

  @override
  int get hashCode => Object.hash(AttachSource$Pasted, localKey);

  @override
  String toString() => 'AttachSource.pasted($localKey)';
}

/// A width and a height in pixels.
@immutable
final class AttachDimensions {
  /// Dimensions of [width] by [height].
  const AttachDimensions(this.width, this.height)
    : assert(width >= 0 && height >= 0, 'dimensions are never negative');

  /// The width in pixels.
  final int width;

  /// The height in pixels.
  final int height;

  /// The longer side.
  int get longSide => width > height ? width : height;

  @override
  bool operator ==(Object other) =>
      other is AttachDimensions &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => 'AttachDimensions($width x $height)';
}

/// What the intake learnt about an item. Every fact may be unknown (null):
/// a file dialog knows a size and a name, a library asset dimensions and a
/// duration.
@immutable
final class AttachFacts {
  /// Facts, each optional.
  const AttachFacts({
    this.byteSize,
    this.dimensions,
    this.duration,
    this.mimeType,
    this.name,
    this.modified,
  });

  /// The size in bytes; checked against the attach limits' file size limit.
  final int? byteSize;

  /// The pixel size of a photo, video or animation.
  final AttachDimensions? dimensions;

  /// The running time of a video, animation or audio file.
  final Duration? duration;

  /// The MIME type.
  final String? mimeType;

  /// The file name shown for a document row.
  final String? name;

  /// When the source was last modified.
  final DateTime? modified;

  /// The same facts under another [name].
  AttachFacts renamed(String name) => AttachFacts(
    byteSize: byteSize,
    dimensions: dimensions,
    duration: duration,
    mimeType: mimeType,
    name: name,
    modified: modified,
  );

  /// The same facts with what was read out of the source itself, where the pick
  /// did not tell it.
  AttachFacts measured({AttachDimensions? dimensions, Duration? duration}) =>
      AttachFacts(
        byteSize: byteSize,
        dimensions: this.dimensions ?? dimensions,
        duration: this.duration ?? duration,
        mimeType: mimeType,
        name: name,
        modified: modified,
      );

  @override
  bool operator ==(Object other) =>
      other is AttachFacts &&
      other.byteSize == byteSize &&
      other.dimensions == dimensions &&
      other.duration == duration &&
      other.mimeType == mimeType &&
      other.name == name &&
      other.modified == modified;

  @override
  int get hashCode =>
      Object.hash(byteSize, dimensions, duration, mimeType, name, modified);
}

/// A self-destruct timer on one item: seen once, or gone a while after it
/// is opened.
///
/// An item with a timer is never grouped and cannot be scheduled; the send
/// plan enforces both.
@immutable
final class AttachTimer {
  /// Gone after it is viewed once.
  const AttachTimer.once() : after = null;

  /// Gone [after] it is opened.
  const AttachTimer.after(Duration this.after);

  /// The time after opening; null for [AttachTimer.once].
  final Duration? after;

  /// Whether this is [AttachTimer.once].
  bool get isOnce => after == null;

  @override
  bool operator ==(Object other) =>
      other is AttachTimer && other.after == after;

  @override
  int get hashCode => Object.hash(AttachTimer, after);

  @override
  String toString() =>
      isOnce ? 'AttachTimer.once()' : 'AttachTimer.after($after)';
}

/// The name of a file an editor's result owns: a rendered photo, a mask, a
/// picked cover.
///
/// A plain file name, never a path: the host decides the directory and may
/// find it elsewhere on the next run, so a stored path would not survive.
/// Letters, digits, `_`, `-` and `.`, not starting with a dot, so joining it
/// to a directory cannot lead out of it.
extension type const EditFile._(String name) {
  /// The file called [name]; throws an [ArgumentError] when it is not a
  /// plain file name.
  EditFile(String name)
    : this._(
        isValid(name)
            ? name
            : throw ArgumentError.value(name, 'name', 'Not a file name'),
      );

  static final RegExp _shape = RegExp(r'^[A-Za-z0-9_-][A-Za-z0-9._-]*$');

  /// Whether [name] can name a file.
  static bool isValid(String name) => _shape.hasMatch(name);
}

/// An editor's accepted result for an **edited item**: opaque to the model.
///
/// The editor that wrote [recipe], [settings] and [motion] reads them back, and
/// their encoded forms carry their own versions. The model keeps the bytes,
/// compares them and names the [files] that go when the edits do; it never
/// decodes.
@immutable
final class ItemEdits {
  /// A result of the encoded [recipe], [settings] and [motion], owning
  /// [files]. The bytes are copied.
  ItemEdits({
    required List<int> recipe,
    List<int>? settings,
    Iterable<EditFile> files = const [],
    this.overlay,
    List<int>? motion,
  }) : recipe = _frozen(recipe),
       settings = settings == null ? null : _frozen(settings),
       motion = motion == null ? null : _frozen(motion),
       files = List.unmodifiable(
         files.toSet().toList()..sort((a, b) => a.name.compareTo(b.name)),
       );

  /// The encoded recipe. Unmodifiable.
  final Uint8List recipe;

  /// The encoded export settings, when the user chose any. Unmodifiable.
  final Uint8List? settings;

  /// The files the result owns, each once, ordered by name: the rendered
  /// photo, the files the recipe names and those of the [motion]. No other
  /// result owns them.
  final List<EditFile> files;

  /// The one of [files] that holds what is drawn over a video, laid over it
  /// when the item is prepared; null for none.
  final EditFile? overlay;

  /// The encoded description of what moves over the item, laid over it when it
  /// is prepared; null when nothing does. Its files are among [files].
  /// Unmodifiable.
  final Uint8List? motion;

  // A recipe can hold hundreds of kilobytes, and an item's hash reads it.
  late final int _$hash = Object.hash(
    Object.hashAll(recipe),
    switch (settings) {
      final settings? => Object.hashAll(settings),
      null => null,
    },
    Object.hashAll(files),
    overlay,
    switch (motion) {
      final motion? => Object.hashAll(motion),
      null => null,
    },
  );

  static Uint8List _frozen(List<int> bytes) =>
      Uint8List.fromList(bytes).asUnmodifiableView();

  static bool _same<T>(List<T>? a, List<T>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Whether [other] holds the same [recipe], whatever its settings, motion
  /// and files.
  bool hasRecipeOf(ItemEdits other) => _same(recipe, other.recipe);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemEdits &&
          hasRecipeOf(other) &&
          _same(settings, other.settings) &&
          _same(files, other.files) &&
          other.overlay == overlay &&
          _same(motion, other.motion);

  @override
  int get hashCode => _$hash;

  @override
  String toString() =>
      'ItemEdits(${recipe.length} bytes, ${files.length} files)';
}

/// What an **edited item** is sent as and drawn with: what the send plan
/// and preparation read in place of the source.
///
/// Keys are the stable form of a local key, as in [AttachSource.captured].
@immutable
final class DerivedOutput {
  /// An output, rendered at [localKey] or still to be made.
  const DerivedOutput({
    this.localKey,
    this.thumbnailKey,
    this.coverKey,
    this.kind,
    this.dimensions,
    this.duration,
    this.byteSize,
    this.muted = false,
    this.animated = false,
  });

  /// The rendered output's key. Null when nothing is rendered before the
  /// send: a video is prepared from its source and the item's edits.
  final String? localKey;

  /// The key of the edited thumbnail; null to draw the source's.
  final String? thumbnailKey;

  /// The key of the cover chosen for a video; null for none.
  final String? coverKey;

  /// What the item is after the edit, when that is not what it was picked
  /// as (a photo that became a short video).
  final AttachKind? kind;

  /// The pixel size after the edit.
  final AttachDimensions? dimensions;

  /// The running time after the edit (a trimmed video).
  final Duration? duration;

  /// The most bytes the output is expected to have; null when not known. For
  /// a video, which is made after the send, an estimate with room for the
  /// encoder.
  final int? byteSize;

  /// Whether the video has no sound after the edit.
  final bool muted;

  /// Whether the output is an animation (a painted scene that moves).
  final bool animated;

  @override
  bool operator ==(Object other) =>
      other is DerivedOutput &&
      other.localKey == localKey &&
      other.thumbnailKey == thumbnailKey &&
      other.coverKey == coverKey &&
      other.kind == kind &&
      other.dimensions == dimensions &&
      other.duration == duration &&
      other.byteSize == byteSize &&
      other.muted == muted &&
      other.animated == animated;

  @override
  int get hashCode => Object.hash(
    localKey,
    thumbnailKey,
    coverKey,
    kind,
    dimensions,
    duration,
    byteSize,
    muted,
    animated,
  );
}

/// One **attach item**: a thing picked to send, its kind, facts and the
/// per-item state the user set on it.
///
/// Per-item state (spoiler, timer, caption, edits, derived output) travels
/// with the item, so reordering the attach selection keeps it.
@immutable
final class AttachItem {
  /// An item of [kind] from [source].
  const AttachItem({
    required this.id,
    required this.source,
    required this.kind,
    this.facts = const AttachFacts(),
    this.spoiler = false,
    this.timer,
    this.caption,
    this.edits,
    this.derived,
  });

  /// The item's identity in the attach selection.
  final AttachItemId id;

  /// Where the item comes from.
  final AttachSource source;

  /// What the intake classified it as.
  final AttachKind kind;

  /// What the intake learnt about the source.
  final AttachFacts facts;

  /// Whether the item is hidden under a spoiler. A per-item flag inside a
  /// send group; it never breaks one.
  final bool spoiler;

  /// The item's self-destruct timer, if any.
  final AttachTimer? timer;

  /// The item's own caption, apart from the batch caption.
  final RichText? caption;

  /// The editor's result, when the item is an edited item.
  final ItemEdits? edits;

  /// What the edits make of the item, read in place of the source.
  final DerivedOutput? derived;

  /// Whether an editor touched this item.
  bool get isEdited => edits != null || derived != null;

  /// What the item sends as: its kind after the edit when the derived output
  /// names one, an animation for a video that lost its sound, else [kind].
  AttachKind get effectiveKind => switch (derived) {
    DerivedOutput(:final kind?) => kind,
    DerivedOutput(muted: true) when kind == AttachKind.video =>
      AttachKind.animation,
    _ => kind,
  };

  /// The size to hold against a limit: once edited, the output's, null while
  /// it is not known. The source's is then no measure of what is sent.
  int? get effectiveByteSize => switch (derived) {
    final derived? => derived.byteSize,
    null => facts.byteSize,
  };

  /// The pixel size to send: the derived output's when present.
  AttachDimensions? get effectiveDimensions =>
      derived?.dimensions ?? facts.dimensions;

  /// The running time to send: the derived output's when present.
  Duration? get effectiveDuration => derived?.duration ?? facts.duration;

  /// Whether the item sends as an animation: its effective kind, or a
  /// derived output that moves.
  bool get isAnimated =>
      effectiveKind == AttachKind.animation || (derived?.animated ?? false);

  /// Whether the item sends as a video with no sound (from its derived
  /// output; the intake's silent videos are already [AttachKind.animation]).
  bool get isMuted => derived?.muted ?? false;

  /// The same pick to go as a file: kind [AttachKind.file], the source, the
  /// facts and the caption kept, so a library photo or video is sent as its
  /// original. What only media has (a spoiler, a timer, an editor's edits)
  /// goes.
  ///
  /// The id is kept too: an attach selection holds an asset once, as media
  /// or as a file, whichever was picked first.
  AttachItem asFile() => copyWith(
    kind: AttachKind.file,
    spoiler: false,
    clearTimer: true,
    clearEdits: true,
    clearDerived: true,
  );

  /// A copy with the named fields replaced. [timer], [caption], [edits] and
  /// [derived] are cleared by passing [clearTimer], [clearCaption],
  /// [clearEdits] and [clearDerived].
  AttachItem copyWith({
    AttachKind? kind,
    AttachFacts? facts,
    bool? spoiler,
    AttachTimer? timer,
    bool clearTimer = false,
    RichText? caption,
    bool clearCaption = false,
    ItemEdits? edits,
    bool clearEdits = false,
    DerivedOutput? derived,
    bool clearDerived = false,
  }) => AttachItem(
    id: id,
    source: source,
    kind: kind ?? this.kind,
    facts: facts ?? this.facts,
    spoiler: spoiler ?? this.spoiler,
    timer: clearTimer ? null : timer ?? this.timer,
    caption: clearCaption ? null : caption ?? this.caption,
    edits: clearEdits ? null : edits ?? this.edits,
    derived: clearDerived ? null : derived ?? this.derived,
  );

  /// The item as it was picked, its edits and derived output gone and the
  /// rest kept. The result's files stay until whoever stores the item lets
  /// them go (`AttachDraftStore.write`).
  AttachItem withoutEdits() => copyWith(clearEdits: true, clearDerived: true);

  @override
  bool operator ==(Object other) =>
      other is AttachItem &&
      other.id == id &&
      other.source == source &&
      other.kind == kind &&
      other.facts == facts &&
      other.spoiler == spoiler &&
      other.timer == timer &&
      other.caption == caption &&
      other.edits == edits &&
      other.derived == derived;

  @override
  int get hashCode => Object.hash(
    id,
    source,
    kind,
    facts,
    spoiler,
    timer,
    caption,
    edits,
    derived,
  );

  @override
  String toString() => 'AttachItem($id, ${kind.name})';
}
