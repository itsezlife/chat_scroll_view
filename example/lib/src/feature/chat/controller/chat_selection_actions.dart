import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_header_action.dart';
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
  /// The actions of [selection], each a command of [actions] whose outcome
  /// goes to [onOutcome].
  ChatSelectionActions({
    required this.selection,
    required this.actions,
    required this.onOutcome,
    required this.l10n,
  }) {
    selection.addListener(_read);
    _read();
  }

  /// Ids of the actions, for their buttons' keys (`ChatHeader.actionKey`).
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

  /// The chat's commands, and what they may do to the selected messages now.
  /// The selection notifies when the answers change
  /// (`ChatSelectionController.reapplyCanCopy`).
  final ChatActions actions;

  /// Hears what each pressed action came to.
  final ValueChanged<ChatActionOutcome> onOutcome;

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
    final lone = switch (ids.toList()) {
      [final id] => id,
      _ => null,
    };
    return [
      if (actions.selectionSaveEntryOf(ids) case final entry?)
        ChatHeaderAction(
          id: saveId,
          label: entry.label.text(l10n()),
          icon: ChromeIcon(MessageMenuIcons.saveOf(entry.destination)),
          onPressed: () => onOutcome(actions.saveSelected(entry)),
        ),
      if (lone != null && actions.canEdit(lone))
        ChatHeaderAction(
          id: editId,
          label: l10n().actionEdit,
          icon: const ChromeIcon(ChromeIconId.edit),
          onPressed: () => onOutcome(actions.editSelected()),
        ),
      if (lone != null)
        ChatHeaderAction(
          id: selectTextId,
          label: l10n().actionSelectText,
          icon: const ChromeIcon(ChromeIconId.selectText),
          onPressed: () => onOutcome(actions.selectText()),
        ),
      if (actions.canCopy(ids))
        ChatHeaderAction(
          id: copyId,
          label: l10n().actionCopy,
          icon: const ChromeIcon(ChromeIconId.copy),
          onPressed: () => onOutcome(actions.copySelected()),
        ),
      ChatHeaderAction(
        id: deleteId,
        label: l10n().actionDelete,
        icon: const ChromeIcon(ChromeIconId.delete),
        onPressed: () => onOutcome(actions.deleteSelected()),
      ),
    ];
  }
}
