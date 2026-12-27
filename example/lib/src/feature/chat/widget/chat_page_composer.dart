import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_page_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_lead.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_search_field.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_bottom_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/chat_media_edit.dart';
import 'package:flutter/widgets.dart';

/// The composer at the bottom of a chat's page, the search's panel in its
/// place while the user searches.
///
/// It is under one key before the chat is there and after, so the field goes
/// on with its text, its focus and its keyboard as the chat lands; the chat
/// adds what needs its messages.
///
/// In a preview the composer is laid out offstage (not painted, no input, no
/// focus, no tickers) and the viewport keeps no room for it (only the
/// preview's gap): its extent is known, so the expand reserves its true room
/// in the frame the card snaps, and no row moves a frame later.
class ChatPageComposer extends StatelessWidget {
  /// The composer of [lead]'s chat, in [chrome]'s places.
  const ChatPageComposer({
    required this.chrome,
    required this.lead,
    required this.selection,
    required this.previewing,
    this.mediaEdit,
    this.onOpenMessage,
    this.onEditLast,
    super.key,
  });

  /// The page's places and its search.
  final ChatPageChrome chrome;

  /// The composer itself.
  final ChatLead lead;

  /// What is selected of the messages.
  final ChatSelectionController selection;

  /// Whether the chat is shown as a preview.
  final bool previewing;

  /// See [ChatBottomChrome.mediaEdit].
  final ChatMediaEdit? mediaEdit;

  /// See [ChatBottomChrome.onOpenMessage].
  final ValueChanged<int>? onOpenMessage;

  /// See [ChatBottomChrome.onEditLast].
  final bool Function()? onEditLast;

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: previewing,
    child: TickerMode(
      enabled: !previewing,
      child: ExcludeFocus(
        excluding: previewing,
        child: ChatRecordBox(
          child: ChatBottomChrome(
            input: lead.input,
            selection: selection,
            islandKey: chrome.islandKey,
            anchorSpace: chrome.panelSpace,
            bulletins: lead.feedback.bulletins,
            // Over the page, not this place in it: the chat may land while
            // the sheet is up.
            onAttachPressed: () =>
                unawaited(lead.surfaces.overChat(lead.attach.open)),
            onVoicePressed: () => lead.feedback.showNotBuilt(NotBuilt.voice),
            mediaEdit: mediaEdit,
            onOpenMessage: onOpenMessage,
            onEditLast: onEditLast,
            searching: chrome.search.select((s) => !s.isClosed),
            searchPanel: const ChatSearchPanel(),
          ),
        ),
      ),
    ),
  );
}
