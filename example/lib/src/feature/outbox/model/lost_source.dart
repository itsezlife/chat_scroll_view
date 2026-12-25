import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:mpx_transfer/mpx_transfer.dart' show SourceBytes;

/// What is gone of an item that failed for its source.
enum LostSource {
  /// The file it was picked as.
  file,

  /// The edited photo, which cannot be made again: another photo goes as it
  /// is picked.
  edit,

  /// The same, asked again: what the user picked was no photo.
  notAPhoto,
}

/// Asks the user for the source of [item] again, telling what is [lost]; null
/// when they gave none.
typedef AskForLostSource =
    Future<SourceBytes?> Function(MediaItemId item, LostSource lost);
