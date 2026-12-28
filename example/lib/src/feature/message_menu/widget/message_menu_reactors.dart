import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/chat_reactor_people.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_gap_band.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_pointer_row.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// Who reacted while one message menu is up. The list is asked for as the
/// menu opens, so the page mostly opens on it.
final class MessageMenuReactorsSession {
  /// Asks for the list of [reactors], whose people look as [_people] says, in
  /// a menu of [_chrome].
  MessageMenuReactorsSession(
    MessageReactors reactors,
    this._people,
    this._chrome,
  ) : _lists = ReactorsLists(reactors)..listOf(null);

  final ReactorsLists _lists;
  final ChatReactorPeople _people;
  final MessageMenuChrome _chrome;
  Reactor? _picked;

  /// [rows] with the row of who reacted: first, a band under it, on a phone;
  /// last, under a separator, on a desktop.
  List<ChatMessageMenuItem> withRow(
    BuildContext context,
    List<ChatMessageMenuItem> rows,
  ) {
    final row = _row(context);
    return _chrome.isDesktopPopup
        ? [
            ...rows,
            ChatMessageMenuItem.custom(
              builder: (_) => const MessageMenuPointerSeparator(),
            ),
            row,
          ]
        : [
            row,
            ChatMessageMenuItem.custom(
              builder: (_) => const MessageMenuGapBand(),
            ),
            ...rows,
          ];
  }

  ChatMessageMenuItem _row(BuildContext context) {
    final motion = ChromeMotionScope.maybeOf(context);
    final people = _people.people;
    return ChatMessageMenuItem.page(
      duration: (motion ?? ChromeMotionData.standard).speed.scale(
        ChromeMenuTiming.page.duration,
      ),
      row: (context, open) => _chrome.isDesktopPopup
          ? ReactorsMenuRow(
              reactors: _lists.of,
              people: people,
              onTap: open,
              style: MessageMenuPointerRow.menuStyle,
              colors: MessageMenuPointerRow.colorsOf(context),
            )
          : ReactorsMenuRow(reactors: _lists.of, people: people, onTap: open),
      page: (context, page) => ReactorsMenuPage(
        lists: _lists,
        people: people,
        onBack: page.back,
        onOpenUser: (reactor) {
          _picked = reactor;
          page.close();
        },
      ),
    );
  }

  /// The menu has its outcome: the person pressed in it opens, over the chat
  /// it uncovers.
  void end() {
    _lists.dispose();
    if (_picked case final reactor?) _people.open(_lists.of, reactor);
  }
}
