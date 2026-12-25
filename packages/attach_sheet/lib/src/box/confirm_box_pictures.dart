import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:mpx_core/mpx_core.dart';

/// The pictures of a confirm box's items, and how large they are: told by the
/// intake or the edit, else [learn]ed as the first pixels come.
final class ConfirmBoxPictures with ChangeNotifier {
  /// The pictures of the files in [items].
  ConfirmBoxPictures(this._items);

  final IntakeItems _items;
  final Map<MediaKey, Size> _learned = {};

  /// The picture an edit made of [item], as an accepted one is shown; null
  /// for an item without an edit.
  static MediaDescriptor? editedOf(AttachItem item) =>
      switch (item.derived?.thumbnailKey) {
        final text? => switch (MediaKey.tryParse(text)) {
          final key? => MediaDescriptor(
            key: key,
            kind: MediaKind.still,
            dimensions: switch (item.effectiveDimensions) {
              final d? => MediaDimensions(d.width, d.height),
              null => null,
            },
          ),
          null => null,
        },
        null => null,
      };

  /// The picture of [item]: its edit's, else the picked one; null for an item
  /// without a picture.
  MediaDescriptor? of(AttachItem item) =>
      editedOf(item) ?? _items.pictureOf(item);

  /// The size of [item]'s picture in pixels. Of one only [learn]ed the ratio
  /// is known: it counts as a large picture. Null until it is read.
  Size? sizeOf(AttachItem item) => switch (item.effectiveDimensions) {
    final d? when d.width > 0 && d.height > 0 => Size(
      d.width.toDouble(),
      d.height.toDouble(),
    ),
    _ => _learned[of(item)?.key],
  };

  // The longer side of a picture whose size is not known.
  static const double _large = 4096;

  /// The picture of [key] came, decoded to [size]: any size of the picture's
  /// ratio, often a small one. Tells the listeners once.
  void learn(MediaKey key, Size size) {
    if (size.isEmpty || _learned.containsKey(key)) return;
    _learned[key] = size * (_large / size.longestSide);
    notifyListeners();
  }
}
