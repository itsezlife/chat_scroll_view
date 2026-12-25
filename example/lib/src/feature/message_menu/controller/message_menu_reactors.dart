import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/demo_reactor_people.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_chrome.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// Who reacted, for the message menu: [of] answers for a message id, [host]
/// says how the chat's people look and what opening one does.
final class MessageMenuReactors {
  /// The menu's reactors.
  const MessageMenuReactors({required this.of, required this.host});

  /// Who reacted to the message with the given id; null for one the server
  /// does not store.
  final MessageReactors? Function(int messageId) of;

  /// The chat screen's seams.
  final ChatBodyHost host;

  /// The session of a menu over the message [messageId]; null where the menu
  /// has no row.
  MessageMenuReactorsSession? open(int messageId) => switch (of(messageId)) {
    final reactors? when reactors.hasMenuRow => MessageMenuReactorsSession._(
      reactors,
      DemoReactorPeople(host),
    ),
    _ => null,
  };
}

/// Who reacted while one message menu is up. The list is asked for as the
/// menu opens, so the page mostly opens on it.
final class MessageMenuReactorsSession {
  MessageMenuReactorsSession._(MessageReactors reactors, this._people)
    : _lists = ReactorsLists(reactors)..listOf(null);

  final ReactorsLists _lists;
  final DemoReactorPeople _people;
  Reactor? _picked;

  /// [rows] with the row of who reacted: first, a band under it, on a phone;
  /// last, under a separator, on a desktop.
  List<ChatMessageMenuItem> withRow(
    BuildContext context,
    List<ChatMessageMenuItem> rows, {
    required ChatMessageMenuPresentation presentation,
  }) {
    final row = _row(context, presentation);
    return MessageMenuChrome.isDesktopPopup(presentation)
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

  ChatMessageMenuItem _row(
    BuildContext context,
    ChatMessageMenuPresentation presentation,
  ) {
    final motion = ChromeMotionScope.maybeOf(context);
    final people = _people.people;
    return ChatMessageMenuItem.page(
      duration: (motion ?? ChromeMotionData.standard).speed.scale(
        ChromeMenuTiming.page.duration,
      ),
      row: (context, open) => MessageMenuChrome.isDesktopPopup(presentation)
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
