import 'package:content_model/content_model.dart' show MediaItemId, PastedMedia;

/// What the composer asks of the chat's media: the media half of the edit
/// whose text it holds, and where pasted files go.
abstract interface class ComposerMedia {
  /// Whether the text of the message [id] may be saved now; tells the user
  /// why when it may not.
  bool maySaveText(int id);

  /// The spoilers the edit of the message [id] changes, by item, saved with
  /// its text; empty for none.
  Map<MediaItemId, bool> spoilersOf(int id);

  /// Takes [media] pasted into the composer: true when it went into an edit
  /// or a box, or its refusal was told, false when none of it could be read;
  /// null leaves it to the composer.
  Future<bool?> takePasted(List<PastedMedia> media);
}
