import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_selection_actions.dart';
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
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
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
                chat: 'chat',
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
