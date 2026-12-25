import 'package:meta/meta.dart';
import 'package:mpx_core/mpx_core.dart'
    show MediaDescriptor, MediaKey, RecipeAssetId;
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;

/// Where an outgoing item's picture comes from until the server has it:
/// the media it was picked as (a library asset, a capture) or a file.
@immutable
sealed class OutgoingSource {
  const OutgoingSource._();

  /// The item is the media under [key].
  const factory OutgoingSource.key(MediaKey key) = OutgoingSource$Key;

  /// The item is the file at [path].
  const factory OutgoingSource.file(String path) = OutgoingSource$File;

  /// The item is a video with an edit that its publish job applies: its
  /// picture is [cover] and [files] are what the job reads, by their names
  /// among the edits' files. What it was picked as is nowhere in it.
  const factory OutgoingSource.edited({
    required RecipeAssetId? cover,
    required List<RecipeAssetId> files,
  }) = OutgoingSource$Edited;

  /// The source of [encoded], the form [encoded] writes: `key:<media key>`,
  /// `file:<path>` or `edited:<cover>:<file>,<file>`. Throws a
  /// [FormatException] for anything else.
  factory OutgoingSource.parse(String encoded) {
    final colon = encoded.indexOf(':');
    final rest = colon < 0 ? '' : encoded.substring(colon + 1);
    return switch (colon < 0 ? encoded : encoded.substring(0, colon)) {
      _keyTag when rest.isNotEmpty => OutgoingSource.key(MediaKey.parse(rest)),
      _fileTag when rest.isNotEmpty => OutgoingSource.file(rest),
      _editedTag => switch (rest.split(':')) {
        [final cover, final files] => OutgoingSource.edited(
          cover: cover.isEmpty ? null : RecipeAssetId(cover),
          files: [
            if (files.isNotEmpty)
              for (final name in files.split(',')) RecipeAssetId(name),
          ],
        ),
        _ => throw FormatException('Not an outgoing item source', encoded),
      },
      _ => throw FormatException('Not an outgoing item source', encoded),
    };
  }

  static const String _keyTag = 'key';
  static const String _fileTag = 'file';
  static const String _editedTag = 'edited';

  /// The stable form a payload keeps it in.
  String get encoded;

  /// The picture of an edited item, by its name among the edits' files: the
  /// rendered photo or a video's cover; null for anything else.
  RecipeAssetId? get editedFile => null;

  /// Every file of an edit the item is made from, [editedFile] among them.
  Set<RecipeAssetId> get editFiles => {?editedFile};
}

/// [OutgoingSource.key].
final class OutgoingSource$Key extends OutgoingSource {
  /// The media under [key].
  const OutgoingSource$Key(this.key) : super._();

  /// The key the picture is fetched under.
  final MediaKey key;

  @override
  RecipeAssetId? get editedFile => EditedKeys.read(key);

  @override
  String get encoded => '${OutgoingSource._keyTag}:${key.encoded}';

  @override
  bool operator ==(Object other) =>
      other is OutgoingSource$Key && other.key == key;

  @override
  int get hashCode => Object.hash(OutgoingSource$Key, key);
}

/// [OutgoingSource.file].
final class OutgoingSource$File extends OutgoingSource {
  /// The file at [path].
  const OutgoingSource$File(this.path) : super._();

  /// The file's path. User content: never logged.
  final String path;

  @override
  String get encoded => '${OutgoingSource._fileTag}:$path';

  @override
  bool operator ==(Object other) =>
      other is OutgoingSource$File && other.path == path;

  @override
  int get hashCode => Object.hash(OutgoingSource$File, path);

  // The path is the user's: it stays out of logs.
  @override
  String toString() => 'OutgoingSource\$File(${path.length} chars)';
}

/// [OutgoingSource.edited].
final class OutgoingSource$Edited extends OutgoingSource {
  /// The video shown by [cover], made from [files].
  const OutgoingSource$Edited({required this.cover, required this.files})
    : super._();

  /// The picture; null when the edit made none.
  final RecipeAssetId? cover;

  /// What the publish job reads.
  final List<RecipeAssetId> files;

  @override
  RecipeAssetId? get editedFile => cover;

  @override
  Set<RecipeAssetId> get editFiles => {?cover, ...files};

  @override
  String get encoded =>
      '${OutgoingSource._editedTag}:${cover?.value ?? ''}:'
      '${[for (final file in files) file.value].join(',')}';

  @override
  bool operator ==(Object other) =>
      other is OutgoingSource$Edited && other.encoded == encoded;

  @override
  int get hashCode => Object.hash(OutgoingSource$Edited, encoded);
}

/// Where the source of each of the user's outgoing items is told, for its
/// picture to show from there until the server has it.
abstract interface class OutgoingMediaRegistry {
  /// Tells that [key]'s picture comes from [source], and what the item is
  /// ([descriptor]) where it is known. [isMade] says that its publish job made
  /// another file of it than it was picked as, for one whose [source] does not
  /// tell.
  void know(
    MediaKey key,
    OutgoingSource source, {
    MediaDescriptor? descriptor,
    bool isMade = false,
  });
}
