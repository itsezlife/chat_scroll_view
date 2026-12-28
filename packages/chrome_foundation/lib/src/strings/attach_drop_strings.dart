import 'package:meta/meta.dart';

/// The words on the **drop cards**: what files dragged over the chat read
/// before they are let go. A card has a title and a second line, which read
/// on as one sentence ("Drop images here" / "to send them without
/// compression").
@immutable
final class AttachDropStrings {
  /// Drop strings with every member given.
  const AttachDropStrings({
    required this.imagesHere,
    required this.photosHere,
    required this.mediaHere,
    required this.filesHere,
    required this.folderHere,
    required this.toSendUncompressed,
    required this.toSendQuick,
    required this.toSendAsMedia,
    required this.toSendAsFiles,
    required this.toSendFolderFiles,
    required this.filesHereToSend,
    required this.quickly,
    required this.uncompressed,
    required this.addItems,
  });

  // --- Titles ---

  /// Over pictures that would go uncompressed.
  final String imagesHere;

  /// Over pictures that would go as photos.
  final String photosHere;

  /// Over photos and videos that would go as media.
  final String mediaHere;

  /// Over files of any kind.
  final String filesHere;

  /// Over one folder.
  final String folderHere;

  // --- Second lines ---

  /// Under [imagesHere].
  final String toSendUncompressed;

  /// Under [photosHere] and one that takes a picture.
  final String toSendQuick;

  /// Under [mediaHere].
  final String toSendAsMedia;

  /// Under [filesHere].
  final String toSendAsFiles;

  /// Under [folderHere].
  final String toSendFolderFiles;

  // --- The web's wording ---

  /// The web's one title, over both of its cards.
  final String filesHereToSend;

  /// The web's second line of the media card.
  final String quickly;

  /// The web's second line of the files card.
  final String uncompressed;

  /// The web's card over an open confirm box, for a number of items; null
  /// where the browser does not tell how many.
  final String Function(int? count) addItems;
}
