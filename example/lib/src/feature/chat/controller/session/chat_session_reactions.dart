import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatScrollController;
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_extent.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/chat_moments.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reader.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_reactions_binding.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/chat_unread_reactions_host.dart';
import 'package:chat_ui/chat_ui.dart'
    show ReactionFlight, UnreadReactionsController;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeCues;
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' show Rect;

/// The open chat's reactions: how one is chosen and flies to its chip, what
/// the user may do with them, and which of them the user has not seen.
///
/// The choices themselves are the outbox's (`OutboxChat.reactions`), which
/// outlives the chat.
final class ChatSession$Reactions {
  /// The reactions in [chat] of [kind], called [title]: [account]'s server
  /// says the [rights] and counts the unread ones, read as [scroll] brings
  /// them where [reader] sees them. [set] is which there are. A picked one
  /// joins [recents].
  /// [softKeyboard] stands under the picker.
  ChatSession$Reactions(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required ChatDeliveryKind kind,
    required String title,
    required Account account,
    required AppReactionSet set,
    required RecentsStore recents,
    required ChatScrollController scroll,
    required ChatReader reader,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required SoftKeyboardPort softKeyboard,
    required List<Reaction> Function(int id) offeredAt,
  }) {
    final outbox = chat.outbox;
    final server = account.backend.reactions;
    flight = teardowns.own(
      // A phone's tick as the effect starts.
      ReactionFlight(
        set: set,
        onEffect: () => ChromeCues.play(ChatMoments.reactionLanded),
      ),
      (flight) => flight.dispose(),
    );
    choice = MessageReactionChoice(
      reactions: outbox.reactions,
      flight: flight,
      recents: recents,
    );
    keyboard = teardowns.own(
      SoftKeyboardExtent(softKeyboard, safeBottom: () => safeBottom),
      (keyboard) => keyboard.dispose(),
    );
    rights.host.followReactionRights(() => server.rightsIn(chat.chatId));
    // Read once here: the next chat over this outbox puts its own.
    final refresh = rights.host.refreshReactionRights;
    outbox.onReactionRefused = refresh;
    teardowns.add(() {
      if (outbox.onReactionRefused == refresh) outbox.onReactionRefused = null;
    });
    unread = switch (account) {
      Account$Synced(:final sync) when chat.followsAccount => () {
        final counted = teardowns.own(
          sync.unreadReactionsOf(chat.chatId),
          (counted) => counted.dispose(),
        );
        return teardowns.own(
          UnreadReactionsController(
            chat: chat.chatId,
            kind: kind.chatKind,
            server: counted,
            reading: reader.gate,
            source: server.unread,
            host: ChatUnreadReactionsHost(
              chatId: chat.chatId,
              actions: account.outbox.actions,
              follow: (told) => sync.followReactionsOf(chat.chatId, told),
              clipOf: () => visibleBand?.call(),
              moving: () => scroll.isAnimating || (isArriving?.call() ?? false),
              scrollTo: (message) async {
                final row = outbox.binding.rowOfServer(message);
                if (row == null) return;
                await scroll.animateTo(row, highlight: false, alignment: 0.5);
              },
              scrollBy: (by) async => scroll.animateBy(-by),
            ),
            flight: flight,
          ),
          (unread) => unread.dispose(),
        );
      }(),
      _ => null,
    };
    if (unread case final unread?) {
      outbox.unreadReactions = unread;
      teardowns.add(() {
        if (identical(outbox.unreadReactions, unread)) {
          outbox.unreadReactions = null;
        }
      });
    }
    binding = MessageReactionsBinding(
      chat: outbox.reactions,
      set: set,
      kind: kind.chatKind,
      flight: flight,
      unread: unread,
      offeredAt: offeredAt,
      peerName: title,
      onOpenUser: (person) => feedback.showNotice(
        feedback.l10n.reactorProfile(binding.nameOf(person, feedback.l10n)),
      ),
    );
  }

  /// Takes a chosen reaction to its chip.
  late final ReactionFlight flight;

  /// The one way a reaction is chosen in the chat.
  late final MessageReactionChoice choice;

  /// The unread ones, read as their messages come into view; null for a chat
  /// whose server counts none.
  late final UnreadReactionsController? unread;

  /// How far the soft keyboard reaches up, which the picker stands on.
  late final SoftKeyboardExtent keyboard;

  /// What the message bodies take from the chat's reactions.
  late final MessageReactionsBinding binding;

  /// The window's bottom safe area now.
  double safeBottom = 0;

  /// Where the chat shows its messages now, in global coordinates: the
  /// screen's to say while the chat is on it.
  Rect? Function()? visibleBand;

  /// Whether the chat's page is still coming in: what shows meanwhile is not
  /// seen yet. The screen's to say.
  bool Function()? isArriving;
}
