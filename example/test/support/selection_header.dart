import 'package:chat_scroll_view_example/src/features/chat/widgets/chat_header.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/chat_selection_actions.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/material.dart';

/// A connection that stays online.
final _online = ValueNotifier<ConnectionStatus>(ConnectionStatus.online);

/// The chat's header over [actions], as the chat binds it: its count and
/// actions follow the selection, in the chrome's theme and strings.
Widget selectionHeader(ChatSelectionActions actions) => ChromeThemeScope(
  palette: const ChromePalette.dark(),
  child: ChromeStringsScope(
    strings: ChromeStringsPresets.english,
    child: MaterialApp(
      home: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ValueListenableBuilder<ChatHeaderSelection>(
              valueListenable: actions,
              builder: (context, selected, _) => ChatHeader(
                title: 'Chat',
                status: _online,
                avatarColor: const Color(0xFF5E9E8A),
                onBack: () async {
                  actions.selection.clear();
                  return false;
                },
                selectionCount: selected.count,
                selectionActions: selected.actions,
                selectionCapHits: actions.selection.capHits,
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);
