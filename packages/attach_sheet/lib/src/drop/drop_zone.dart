import 'package:meta/meta.dart';

/// Names a drop card, in its key and for a host's builder. A host's own
/// policy may use names of its own.
extension type const DropZoneId(String value) {
  /// Sends as files.
  static const files = DropZoneId('files');

  /// Sends as media.
  static const media = DropZoneId('media');

  /// Sends a folder's files.
  static const folder = DropZoneId('folder');

  /// Adds to the open box.
  static const add = DropZoneId('add');
}

/// What a drop on a card does.
enum DropMeaning {
  /// Sends everything as files, uncompressed.
  files,

  /// Sends photos and videos as media.
  media,

  /// Adds to the open box, in the way it sends.
  add;

  /// Whether the drop goes as files; null for the box's own way.
  bool? get asFiles => switch (this) {
    files => true,
    media => false,
    add => null,
  };
}

/// One **drop zone**: a card files can be let go on, its words and what the
/// drop does.
@immutable
final class DropZone {
  /// A zone.
  const DropZone({
    required this.id,
    required this.title,
    required this.meaning,
    this.subtitle,
  });

  /// Which card it is.
  final DropZoneId id;

  /// The first line.
  final String title;

  /// The second line; null for none.
  final String? subtitle;

  /// What a drop on it does.
  final DropMeaning meaning;

  @override
  bool operator ==(Object other) =>
      other is DropZone &&
      other.id == id &&
      other.title == title &&
      other.subtitle == subtitle &&
      other.meaning == meaning;

  @override
  int get hashCode => Object.hash(id, title, subtitle, meaning);

  @override
  String toString() => 'DropZone(${id.value}, $title, ${meaning.name})';
}
