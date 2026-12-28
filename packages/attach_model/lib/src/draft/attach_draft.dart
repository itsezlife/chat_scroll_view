import 'package:attach_model/src/item/attach_item.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// The **attach draft**: what the user picked for one chat and did not send
/// yet, with its captions and edits.
///
/// A value: the attach selection makes one and is refilled from one, and
/// `AttachDraftStore` keeps it across restarts. Whether an item's source
/// still exists (an asset deleted meanwhile, a browser blob after a reload)
/// is the host's to check before it restores the draft.
@immutable
final class AttachDraft {
  /// A draft of [items], in order, each carrying its own caption, with the
  /// shared [caption]. An item named twice keeps its first occurrence.
  AttachDraft({
    required Iterable<AttachItem> items,
    this.caption = RichText.empty,
  }) : items = _distinct(items);

  /// The items, in selection order. Unmodifiable.
  final List<AttachItem> items;

  /// The shared caption.
  final RichText caption;

  /// Whether there is nothing to keep: no items. A caption without them is
  /// the composer's text.
  bool get isEmpty => items.isEmpty;

  static List<AttachItem> _distinct(Iterable<AttachItem> items) {
    final seen = <AttachItemId>{};
    return List.unmodifiable(items.where((item) => seen.add(item.id)));
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AttachDraft ||
        other.caption != caption ||
        other.items.length != items.length) {
      return false;
    }
    for (var i = 0; i < items.length; i++) {
      if (other.items[i] != items[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(caption, Object.hashAll(items));

  @override
  String toString() => 'AttachDraft(${items.length} items)';
}
