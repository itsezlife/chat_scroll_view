import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What the host knows about a document sent in a message: its content key,
/// its name, its type and its size.
@immutable
final class ChatDocument {
  /// A document of [key], called [name].
  const ChatDocument({
    required this.key,
    required this.name,
    this.mimeType,
    this.byteSize,
  });

  /// How a message names a document it sends: `![name](file:id)`, the id
  /// answered by whoever holds the document.
  static const String scheme = 'file';

  /// The document's content.
  final ContentKey key;

  /// The file name shown in its row.
  final String name;

  /// Its media type, when the host knows it.
  final String? mimeType;

  /// Its size in bytes, when the host knows it.
  final int? byteSize;

  @override
  bool operator ==(Object other) =>
      other is ChatDocument &&
      other.key == key &&
      other.name == name &&
      other.mimeType == mimeType &&
      other.byteSize == byteSize;

  @override
  int get hashCode => Object.hash(key, name, mimeType, byteSize);
}
