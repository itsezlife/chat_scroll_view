import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditKeys;

/// What a key asks of a confirm box.
///
/// Which keys ask for it is a map, [standard]; a host changes it with
/// `ConfirmBoxStyle.copyWith(shortcuts:)`. One that is not in the map, or has
/// no keys there, is not heard.
///
/// | | [standard] |
/// | --- | --- |
/// | [cancel] | Escape |
/// | [submit] | Enter, but not with Shift |
/// | [add] | Ctrl+O |
/// | [itemMenu] | Ctrl+O |
/// | [editItem] | Ctrl+E |
///
/// Ctrl is Cmd on an Apple system. Two may have the same keys: the box takes
/// the first that it offers, and [add] is only offered by a box that sends,
/// [itemMenu] and [editItem] by the box of a message being edited.
enum ConfirmBoxShortcut {
  /// Closes the emoji panel, and without one the box.
  cancel,

  /// Send, or Save. Never while an input method composes.
  submit,

  /// Opens the file dialog and adds what comes back.
  add,

  /// Opens the menu of the one item of an edit.
  itemMenu,

  /// Opens the one item of an edit in the editor.
  editItem;

  /// The keys of both families.
  static const Map<ConfirmBoxShortcut, List<EditKeys>> standard = {
    cancel: [EditKeys(LogicalKeyboardKey.escape)],
    submit: [
      EditKeys(LogicalKeyboardKey.enter, withShift: false),
      EditKeys(LogicalKeyboardKey.numpadEnter, withShift: false),
    ],
    add: [EditKeys.command(LogicalKeyboardKey.keyO)],
    itemMenu: [EditKeys.command(LogicalKeyboardKey.keyO)],
    editItem: [EditKeys.command(LogicalKeyboardKey.keyE)],
  };

  /// What [event] asks for in [shortcuts], with the keys [held] beside it, in
  /// the order of the map; nothing for a key that is held down or let go.
  ///
  /// [isApple] is whether the keyboard is an Apple system's, in a browser too
  /// (`EditShortcut.isOnApple`).
  static Iterable<ConfirmBoxShortcut> of(
    KeyEvent event, {
    required Set<LogicalKeyboardKey> held,
    required bool isApple,
    Map<ConfirmBoxShortcut, List<EditKeys>> shortcuts = standard,
  }) => switch (event) {
    KeyDownEvent() => [
      for (final MapEntry(key: shortcut, value: keys) in shortcuts.entries)
        if (keys.any((it) => it.accepts(event, held: held, isApple: isApple)))
          shortcut,
    ],
    _ => const [],
  };

  /// Whether [a] and [b] give the same keys to the same things.
  static bool areSame(
    Map<ConfirmBoxShortcut, List<EditKeys>> a,
    Map<ConfirmBoxShortcut, List<EditKeys>> b,
  ) =>
      identical(a, b) ||
      a.length == b.length &&
          a.entries.every((entry) => listEquals(entry.value, b[entry.key]));
}
