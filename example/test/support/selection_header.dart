import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_header_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_selection_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_header_action.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_ui/chat_ui.dart' show ChatHeaderController;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/material.dart';

/// A connection that stays online.
final _online = ValueNotifier<ConnectionStatus>(ConnectionStatus.online);

/// The chat's header over [actions], as the chat binds it: its count and
/// actions follow the selection, in the chrome's theme and strings.
Widget selectionHeader(ChatSelectionActions actions) =>
    _SelectionHeader(actions: actions);

class _SelectionHeader extends StatefulWidget {
  const _SelectionHeader({required this.actions});

  final ChatSelectionActions actions;

  @override
  State<_SelectionHeader> createState() => _SelectionHeaderState();
}

class _SelectionHeaderState extends State<_SelectionHeader> {
  final ChatHeaderController<ChatHeaderAction> _header = ChatHeaderController();

  @override
  void initState() {
    super.initState();
    widget.actions.addListener(_onSelection);
    _onSelection();
  }

  @override
  void didUpdateWidget(_SelectionHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.actions, widget.actions)) return;
    oldWidget.actions.removeListener(_onSelection);
    widget.actions.addListener(_onSelection);
    _onSelection();
  }

  @override
  void dispose() {
    widget.actions.removeListener(_onSelection);
    _header.dispose();
    super.dispose();
  }

  void _onSelection() {
    final (:count, :actions) = widget.actions.value;
    _header.setSelection(count, actions: actions);
  }

  @override
  Widget build(BuildContext context) => ChromeThemeScope(
    palette: const ChromePalette.dark(),
    child: ChromeStringsScope(
      strings: ChromeStringsPresets.english,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ChatHeader(
                controller: _header,
                title: 'Chat',
                status: _online,
                chat: 'chat',
                commands: _EndsSelection(widget.actions),
                selectionCapHits: widget.actions.selection.capHits,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

final class _EndsSelection implements ChatHeaderCommands {
  const _EndsSelection(this._actions);

  final ChatSelectionActions _actions;

  @override
  Future<bool> back() async {
    _actions.selection.clear();
    return false;
  }

  @override
  void openSearch() {}

  @override
  void onMenu({required bool open}) {}
}
