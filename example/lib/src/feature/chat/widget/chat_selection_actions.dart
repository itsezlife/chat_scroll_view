import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_icons.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeIcon, ChromeIconId;
import 'package:flutter/foundation.dart';

/// What the header shows of a message selection: how many messages are
/// selected and the actions on them.
typedef ChatHeaderSelection = ({int count, List<ChatHeaderAction> actions});

/// The actions on the selected messages, as the header's end pill offers
/// them, read again each time the selection notifies (never from a build:
/// an answer such as the save's may report what it offers).
///
/// In the order the actions stand: save, edit, select text, copy, delete.
/// Edit and select text are for one message alone, edit only for one that
/// can be edited; copy is not offered while a selected message may not be
/// copied (protection); save only while the save entry says there is one.
/// Outside a selection the count is 0 and there are no actions; the header
/// keeps the last ones while it leaves the mode.
final class ChatSelectionActions extends ChangeNotifier
    implements ValueListenable<ChatHeaderSelection> {
  /// The actions of [selection].
  ChatSelectionActions({
    required this.selection,
    required this.l10n,
    this.onCopy,
    this.canCopy,
    this.onSelectText,
    this.onEdit,
    this.canEdit,
    this.onDelete,
    this.saveEntryOf,
    this.onSave,
  }) {
    selection.addListener(_read);
    _read();
  }

  /// Ids of the actions, for their buttons' keys ([ChatHeader.actionKey]).
  static const String saveId = 'save';

  /// The edit action's id.
  static const String editId = 'edit';

  /// The select text action's id.
  static const String selectTextId = 'select-text';

  /// The copy action's id.
  static const String copyId = 'copy';

  /// The delete action's id.
  static const String deleteId = 'delete';

  /// The selection read.
  final ChatSelectionController selection;

  /// Copies the selected messages.
  final VoidCallback? onCopy;

  /// Whether the message with the given id may be copied, or null for every
  /// message. The selection notifies when its answers change
  /// (`ChatSelectionController.reapplyCanCopy`).
  final bool Function(int messageId)? canCopy;

  /// Enters the text selection of the one selected message.
  final VoidCallback? onSelectText;

  /// Edits the one selected message.
  final VoidCallback? onEdit;

  /// Whether the message with the given id may be edited, or null for every
  /// message (a sticker has no text to change).
  final bool Function(int messageId)? canEdit;

  /// Deletes the selected messages.
  final VoidCallback? onDelete;

  /// The save entry over the selected messages, or null for none.
  final ChatSaveEntry? Function(Iterable<int> messageIds)? saveEntryOf;

  /// Saves the selected messages' media with the entry [saveEntryOf] gave.
  final ValueChanged<ChatSaveEntry>? onSave;

  /// The app's texts, read as the actions are built.
  final AppLocalizations Function() l10n;

  ChatHeaderSelection _$value = (count: 0, actions: const []);

  @override
  ChatHeaderSelection get value => _$value;

  @override
  void dispose() {
    selection.removeListener(_read);
    super.dispose();
  }

  /// Words the actions again: the language changed while a selection is up.
  void reword() => _read();

  void _read() {
    final count = selection.isSelectionMode ? selection.count : 0;
    _$value = (count: count, actions: count == 0 ? const [] : _actions(count));
    notifyListeners();
  }

  List<ChatHeaderAction> _actions(int count) {
    final ids = selection.selectedIds;
    final lone = ids.length == 1 ? ids.first : null;
    final save = switch ((saveEntryOf, onSave)) {
      (final entryOf?, final onSave?) => switch (entryOf(ids)) {
        final entry? => ChatHeaderAction(
          id: saveId,
          label: entry.label.text(l10n()),
          icon: ChromeIcon(MessageMenuIcons.saveOf(entry.destination)),
          onPressed: () => onSave(entry),
        ),
        null => null,
      },
      _ => null,
    };
    final mayEdit = switch ((canEdit, lone)) {
      (_, null) => count == 1,
      (null, _?) => true,
      (final canEdit?, final id?) => canEdit(id),
    };
    final mayCopy = switch (canCopy) {
      final canCopy? => ids.every(canCopy),
      null => true,
    };
    return [
      ?save,
      if ((onEdit, mayEdit) case (final onEdit?, true))
        ChatHeaderAction(
          id: editId,
          label: l10n().actionEdit,
          icon: const ChromeIcon(ChromeIconId.edit),
          onPressed: onEdit,
        ),
      if ((onSelectText, count) case (final onSelectText?, 1))
        ChatHeaderAction(
          id: selectTextId,
          label: l10n().actionSelectText,
          icon: const ChromeIcon(ChromeIconId.selectText),
          onPressed: onSelectText,
        ),
      if ((onCopy, mayCopy) case (final onCopy?, true))
        ChatHeaderAction(
          id: copyId,
          label: l10n().actionCopy,
          icon: const ChromeIcon(ChromeIconId.copy),
          onPressed: onCopy,
        ),
      if (onDelete case final onDelete?)
        ChatHeaderAction(
          id: deleteId,
          label: l10n().actionDelete,
          icon: const ChromeIcon(ChromeIconId.delete),
          onPressed: onDelete,
        ),
    ];
  }
}
