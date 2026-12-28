import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_offer.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_presenter.dart';
import 'package:content_model/content_model.dart' show PackSource;
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:flutter_test/flutter_test.dart' show Fake;

/// The surfaces of a chat that shows the message menu as the app does, and
/// nothing else.
final class MenuSurfaces extends Fake implements ChatSurfaces {
  @override
  Future<ChatMessageMenuResult?> openMessageMenu(
    BuildContext context,
    MessageMenuOffer offer, {
    required ChatSelectionPolicy selectionPolicy,
    required ChatRowPresence row,
    PackSource? packs,
    MessageMenuReactions? reactions,
  }) => MessageMenuPresenter.show(
    context,
    offer,
    chrome: MessageMenuChrome.current(selectionPolicy),
    selectionPolicy: selectionPolicy,
    row: row,
    packs: packs,
    reactions: reactions,
  );
}
