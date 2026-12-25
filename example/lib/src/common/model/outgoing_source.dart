import 'package:meta/meta.dart';
import 'package:mpx_core/mpx_core.dart' show MediaDescriptor, MediaKey;

/// Where an outgoing item's picture comes from until the server has it:
/// the media it was picked as (a library asset, a capture) or a file.
@immutable
sealed class OutgoingSource {
  const OutgoingSource._();

  /// The item is the media under [key].
  const factory OutgoingSource.key(MediaKey key) = OutgoingSource$Key;

  /// The item is the file at [path].
  const factory OutgoingSource.file(String path) = OutgoingSource$File;

  /// The source of [encoded], the form [encoded] writes: `key:<media key>`
  /// or `file:<path>`. Throws a [FormatException] for anything else.
  factory OutgoingSource.parse(String encoded) {
    final colon = encoded.indexOf(':');
    final rest = colon < 0 ? '' : encoded.substring(colon + 1);
    return switch (colon < 0 ? encoded : encoded.substring(0, colon)) {
      _keyTag when rest.isNotEmpty => OutgoingSource.key(MediaKey.parse(rest)),
      _fileTag when rest.isNotEmpty => OutgoingSource.file(rest),
      _ => throw FormatException('Not an outgoing item source', encoded),
    };
  }

  static const String _keyTag = 'key';
  static const String _fileTag = 'file';

  /// The stable form a payload keeps it in.
  String get encoded;
}

/// [OutgoingSource.key].
final class OutgoingSource$Key extends OutgoingSource {
  /// The media under [key].
  const OutgoingSource$Key(this.key) : super._();

  /// The key the picture is fetched under.
  final MediaKey key;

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

/// Where the source of each of the user's outgoing items is told, for its
/// picture to show from there until the server has it.
abstract interface class OutgoingMediaRegistry {
  /// Tells that [key]'s picture comes from [source], and what the item is
  /// ([descriptor]) where it is known.
  void know(MediaKey key, OutgoingSource source, {MediaDescriptor? descriptor});
}
