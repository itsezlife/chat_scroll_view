import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/chat_document.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One document of [BundledDocuments]: a file in the app bundle, sent in a
/// message as a document.
@immutable
final class BundledDocument implements BundledItem {
  const BundledDocument._(this.id, this.name, this.mimeType, this.byteSize);

  /// The id a message names it by (`![name](file:id)`).
  final String id;

  /// The file name its row shows.
  final String name;

  /// Its media type.
  final String mimeType;

  /// Its size in bytes, as the server would say.
  final int byteSize;

  @override
  ContentKey get key => ContentKey.document('demo-doc:$id');

  /// What its row shows.
  ChatDocument get document => ChatDocument(
    key: key,
    name: name,
    mimeType: mimeType,
    byteSize: byteSize,
  );

  /// A drawing the host previews is described as one (a vector image under
  /// the document's key); any other document as a file the pipeline never
  /// decodes.
  @override
  ContentDescriptor get descriptor =>
      const SvgDocumentPreview().descriptorOf(
        key,
        mimeType: mimeType,
        name: name,
        byteSize: byteSize,
      ) ??
      ContentDescriptor(
        key: key,
        semanticKind: SemanticKind.unknown,
        mediaForm: MediaForm.unknown,
        byteSize: byteSize,
        spokenName: name,
      );

  @override
  String get assetPath => 'assets/documents/$name';
}

/// The documents the demo's conversations send, standing in for files a
/// backend serves: bundled, so their bytes are already here, as a file the
/// user sent or downloaded is.
abstract final class BundledDocuments {
  /// The documents, by id.
  static const List<BundledDocument> all = [
    BundledDocument._('diagram', 'diagram.svg', 'image/svg+xml', 451),
    BundledDocument._('notes', 'notes.txt', 'text/plain', 74),
  ];

  static final Map<String, BundledDocument> _byId = {
    for (final document in all) document.id: document,
  };

  static final Map<ContentKey, BundledDocument> _byKey = {
    for (final document in all) document.key: document,
  };

  /// What a row of [id] shows, or null for an id that is not the demo's.
  static ChatDocument? document(String id) => _byId[id]?.document;

  /// The document of [key], or null for content that is not one.
  static BundledDocument? of(ContentKey key) => _byKey[key];

  /// The body of a message that sends [id] as a document.
  static String bodyOf(String id) {
    final document = _byId[id]!;
    return '![${document.name}](${ChatDocument.scheme}:$id)';
  }
}
