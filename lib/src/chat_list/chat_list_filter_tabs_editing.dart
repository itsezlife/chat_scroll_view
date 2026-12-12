import 'package:content_model/content_model.dart' show ChatFilterId;
import 'package:flutter/foundation.dart' show ValueChanged, listEquals;
import 'package:meta/meta.dart';

/// Where an edit of the folder tabs stands
/// ([ChatListFilterTabsEditing.edit]): the filters' [order] as the user
/// has it now, the order the edit started from ([initial]), and the tab
/// held to move ([dragged]).
@immutable
final class ChatListFilterTabsEdit {
  /// An edit at [order], begun from [initial], [dragged] held.
  ChatListFilterTabsEdit({
    required List<ChatFilterId> order,
    required List<ChatFilterId> initial,
    this.dragged,
  }) : order = List.unmodifiable(order),
       initial = List.unmodifiable(initial);

  /// The filters in the order the user has them now.
  final List<ChatFilterId> order;

  /// Their order when the edit began (or the server's since).
  final List<ChatFilterId> initial;

  /// The tab held to move, or null.
  final ChatFilterId? dragged;

  /// Whether [order] differs from [initial]: ending the edit sends it.
  bool get moved => !listEquals(order, initial);

  @override
  bool operator ==(Object other) =>
      other is ChatListFilterTabsEdit &&
      other.dragged == dragged &&
      listEquals(other.order, order) &&
      listEquals(other.initial, initial);

  @override
  int get hashCode =>
      Object.hash(dragged, Object.hashAll(order), Object.hashAll(initial));

  @override
  String toString() =>
      'ChatListFilterTabsEdit(${order.length}, dragged: $dragged)';
}

/// The folder tabs' edit mode, headless: the tabs wiggle, each user folder
/// shows a remove mark, and a held tab moves among the others. The order
/// is the user's until the edit ends; only then does it go to the server,
/// and only when it changed.
///
/// | Trigger | Edit | Answer |
/// | --- | --- | --- |
/// | [enter] while not editing | the order given, nothing held | true |
/// | [enter] while editing | unchanged | false |
/// | [lift] a tab while editing, none held | that tab held | true |
/// | [lift] otherwise | unchanged | false |
/// | [moveTo] while a tab is held | the tab at the place (clamped) | — |
/// | [drop] | nothing held | — |
/// | [sync] (the filters changed meanwhile) | gone filters out, new ones last; the server's order is the new [ChatListFilterTabsEdit.initial] | — |
/// | [finish] | none | the order when it moved, else null |
/// | [cancel] | none | — |
///
/// "All chats" is not in the order: it stays the first tab.
///
/// The edit listeners ([addEditListener]) hear each change of [edit] (null
/// when the edit ends), from a snapshot; registering a callback twice is a
/// no-op, and a call that changes nothing notifies no one. After [dispose]
/// every call is a silent no-op.
final class ChatListFilterTabsEditing {
  ChatListFilterTabsEdit? _$edit;
  bool _$disposed = false;
  final List<ValueChanged<ChatListFilterTabsEdit?>> _$listeners = [];

  /// The edit running, or null.
  ChatListFilterTabsEdit? get edit => _$edit;

  /// Whether the tabs are being edited.
  bool get editing => _$edit != null;

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  /// Starts editing the filters in [order]; false while editing already.
  bool enter(List<ChatFilterId> order) {
    if (_$disposed || _$edit != null) return false;
    _set(ChatListFilterTabsEdit(order: order, initial: order));
    return true;
  }

  /// Holds [id]'s tab to move it; false when not editing, a tab is held,
  /// or [id] is not in the order.
  bool lift(ChatFilterId id) {
    final edit = _$edit;
    if (_$disposed ||
        edit == null ||
        edit.dragged != null ||
        !edit.order.contains(id)) {
      return false;
    }
    _set(
      ChatListFilterTabsEdit(
        order: edit.order,
        initial: edit.initial,
        dragged: id,
      ),
    );
    return true;
  }

  /// Moves the held tab to [index] in the order, clamped; nothing without
  /// one or at the place it holds.
  void moveTo(int index) {
    final edit = _$edit;
    final dragged = edit?.dragged;
    if (_$disposed || edit == null || dragged == null) return;
    final to = index.clamp(0, edit.order.length - 1);
    if (edit.order.indexOf(dragged) == to) return;
    _set(
      ChatListFilterTabsEdit(
        order: [...edit.order]
          ..remove(dragged)
          ..insert(to, dragged),
        initial: edit.initial,
        dragged: dragged,
      ),
    );
  }

  /// Lets the held tab go where it is.
  void drop() {
    final edit = _$edit;
    if (_$disposed || edit == null || edit.dragged == null) return;
    _set(ChatListFilterTabsEdit(order: edit.order, initial: edit.initial));
  }

  /// The filters are [ids] now (in the server's order): the edit keeps the
  /// user's order of those still there, puts new ones last, and takes
  /// [ids] as the order it is compared with. A held tab that went is let
  /// go.
  void sync(List<ChatFilterId> ids) {
    final edit = _$edit;
    if (_$disposed || edit == null) return;
    final present = {...ids};
    final order = [
      for (final id in edit.order)
        if (present.contains(id)) id,
    ];
    final known = {...order};
    order.addAll([
      for (final id in ids)
        if (!known.contains(id)) id,
    ]);
    final next = ChatListFilterTabsEdit(
      order: order,
      initial: ids,
      dragged: present.contains(edit.dragged) ? edit.dragged : null,
    );
    if (next != edit) _set(next);
  }

  /// Ends the edit: the order when it moved (to send), else null.
  List<ChatFilterId>? finish() {
    final edit = _$edit;
    if (_$disposed || edit == null) return null;
    _set(null);
    return edit.moved ? edit.order : null;
  }

  /// Ends the edit without its order.
  void cancel() {
    if (_$disposed || _$edit == null) return;
    _set(null);
  }

  void _set(ChatListFilterTabsEdit? next) {
    _$edit = next;
    for (final listener in List.of(_$listeners, growable: false)) {
      listener(next);
    }
  }

  /// Hears each change of [edit].
  void addEditListener(ValueChanged<ChatListFilterTabsEdit?> listener) {
    if (_$disposed || _$listeners.contains(listener)) return;
    _$listeners.add(listener);
  }

  /// Stops [listener] hearing [edit].
  void removeEditListener(ValueChanged<ChatListFilterTabsEdit?> listener) =>
      _$listeners.remove(listener);

  /// Drops every listener; later calls are silent no-ops. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$edit = null;
    _$listeners.clear();
  }
}
