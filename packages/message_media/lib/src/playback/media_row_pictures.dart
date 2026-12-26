import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Whether a row can show the moving picture of an item now.
///
/// The one answer the surfaces of a round's picture go by, so that exactly
/// one shows it: the row while [canShow] is true, and a surface of the
/// host's above its screens (a float) while the item plays and it is false.
/// One object for the whole app, given to the chats with
/// [MediaRowPicturesScope]; without one the rows have the picture always.
///
/// A row reports itself while its item is a slot's: whether it shows in its
/// list, and whether its screen does. What it reports is known at the end of
/// a frame, so a surface that comes in for the row waits for the frame after
/// the item started.
final class MediaRowPictures {
  /// No row yet.
  MediaRowPictures();

  final Map<MediaItemId, ValueNotifier<bool>> _can = {};
  final Map<MediaItemId, List<Object>> _showing = {};
  final Map<MediaItemId, Rect> _rects = {};
  bool _disposed = false;

  /// Whether some row can show the picture of [id].
  ValueListenable<bool> canShow(MediaItemId id) =>
      _can.putIfAbsent(id, () => ValueNotifier(false));

  /// Whether [row] is the one that has the picture of [id]: the first of
  /// those that can show it.
  bool has(Object row, MediaItemId id) =>
      identical(_showing[id]?.firstOrNull, row);

  /// Where a row showed the picture of [id] last, in the window's
  /// coordinates, for a surface whose picture flies out of the row or into
  /// it; null when none did.
  Rect? rectOf(MediaItemId id) => _rects[id];

  /// [row] can show the picture of [id] at [rect], or can not. Not to be
  /// called while widgets build.
  void report(Object row, MediaItemId id, {required bool shows, Rect? rect}) {
    if (_disposed) return;
    final rows = _showing.putIfAbsent(id, () => []);
    if (!shows) {
      rows.remove(row);
    } else if (!rows.contains(row)) {
      rows.add(row);
    }
    if (shows && rect != null && has(row, id)) _rects[id] = rect;
    _tell(id);
  }

  /// [row] is gone.
  void withdraw(Object row) {
    if (_disposed) return;
    for (final MapEntry(key: id, value: rows) in _showing.entries.toList()) {
      if (rows.remove(row)) _tell(id);
    }
  }

  void _tell(MediaItemId id) {
    final shows = _showing[id]?.isNotEmpty ?? false;
    if (!shows) _showing.remove(id);
    _can.putIfAbsent(id, () => ValueNotifier(false)).value = shows;
  }

  /// Releases the listenables.
  void dispose() {
    _disposed = true;
    for (final can in _can.values) {
      can.dispose();
    }
  }
}

/// Gives the rows below it the host's [pictures].
class MediaRowPicturesScope extends InheritedWidget {
  /// Provides [pictures] to [child] and below, whose rows never show a
  /// moving picture unless [showsRows].
  const MediaRowPicturesScope({
    required this.pictures,
    required super.child,
    this.showsRows = true,
    super.key,
  });

  /// Which row has a picture.
  final MediaRowPictures pictures;

  /// Whether the rows of this surface may have one; false for a surface that
  /// only looks like a chat (a preview, a list of search results).
  final bool showsRows;

  /// The nearest scope, or null.
  static MediaRowPicturesScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MediaRowPicturesScope>();

  @override
  bool updateShouldNotify(MediaRowPicturesScope oldWidget) =>
      !identical(pictures, oldWidget.pictures) ||
      showsRows != oldWidget.showsRows;
}
