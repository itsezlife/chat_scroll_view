import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatPreImeBackClaim,
        ReactionChipMetrics,
        ReactionChipPolicy$Desktop,
        ReactionChipPolicy$Mobile;
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chat_ui/src/reactions/reaction_menu_look.dart';
import 'package:chat_ui/src/reactions/reaction_style.dart';
import 'package:chat_ui/src/reactions/reactors_controller.dart';
import 'package:chat_ui/src/reactions/reactors_list.dart';
import 'package:chat_ui/src/reactions/reactors_people.dart';
import 'package:chat_ui/src/reactions/reactors_popup_backdrop.dart';
import 'package:chat_ui/src/reactions/reactors_popup_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// Who chose one reaction, in a popup from its chip: a long press on a
/// phone, a secondary click on a desktop. No tabs, no way back: the chip
/// said which reaction.
///
/// The list fills its card edge to edge. On a phone the chat behind it is
/// blurred but for the chip, and the reaction plays, large, over the chip
/// or over the card ([ReactorsPopupBackdrop]). Its measures are the host's
/// ([ReactorsPopupStyle], by `ReactionStyleScope`).
abstract final class ReactorsPopup {
  /// Opens the popup of [reaction] by its [chip] (global), and answers it;
  /// null, and nothing opens, when the reactors of the chip are not
  /// readable ([MessageReactors.opensFrom]).
  ///
  /// A press on a person closes the popup and is told to [onOpenUser].
  static ChromeMenuHandle? show(
    BuildContext context, {
    required MessageReactors reactors,
    required Reaction reaction,
    required Rect chip,
    required ReactorPeople people,
    required ValueChanged<Reactor> onOpenUser,
  }) {
    if (!reactors.opensFrom(reaction)) return null;
    final list = reactors.list(only: reaction);
    final expected = list.state.data.expected;
    final policy = ReactionChipsGeometry.policyOf(context);
    final style = ReactionStyleScope.of(context).reactorsPopup;
    final height = ReactorsList.heightOf(expected);
    final screen = MediaQuery.sizeOf(context);
    final above =
        height < screen.height / 2 && chip.center.dy > screen.height / 2;
    final direction = Directionality.of(context);
    final backdrop = switch (policy) {
      ReactionChipPolicy$Mobile(:final metrics) => () {
        final picture = _pictureOf(reaction, chip, metrics, direction);
        return ReactorsPopupBackdrop.show(
          context,
          style: style,
          reaction: reaction,
          set: people.set,
          chip: chip,
          picture: picture,
          place: style.pictureRect(
            picture: picture,
            card: above
                ? Rect.fromLTWH(
                    chip.left,
                    chip.top - style.chipGap - height,
                    style.width,
                    height,
                  )
                : null,
            screen: screen,
            top: MediaQuery.viewPaddingOf(context).top,
            textDirection: direction,
          ),
        );
      }(),
      ReactionChipPolicy$Desktop() => null,
    };
    List<ChromeMenuEntry> entries(int count) => [
      ChromeMenuEntry.custom(
        height: ReactorsList.heightOf(count),
        minWidth: style.width,
        builder: (_, menu) => ReactorsList(
          reactors: reactors,
          controller: list,
          people: people,
          showsReaction: false,
          onOpenUser: (reactor) {
            menu.close();
            onOpenUser(reactor);
            // The page the host opened covers the chat: no fade over it.
            if (context.mounted && !_isShown(context)) backdrop?.cancel();
          },
        ),
      ),
    ];
    final handle = ChromeMenu.show(
      context,
      anchor: chip.shift(
        Offset(switch (direction) {
          TextDirection.ltr => -style.startOffset,
          TextDirection.rtl => style.startOffset,
        }, 0),
      ),
      look: ReactionMenuLook.withChips(
        policy,
        ChromeMenuStyle.standard.copyWith(
          minWidth: style.width,
          maxWidth: style.width,
          screenMargin: style.screenMargin,
        ),
        dim: backdrop?.isBlurred ?? false ? 0 : style.dimWithoutBlur,
        cornerRadius: style.cornerRadius,
      ),
      placement: ChromeMenuPlacement(
        side: above ? ChromeMenuSide.above : ChromeMenuSide.below,
        align: ChromeMenuAlign.start,
        offset: style.chipGap,
      ),
      entries: entries(expected),
    );
    // A panel under the popup claims the platform's back before the keyboard
    // does: the popup is over it.
    final back = ChatPreImeBackClaim.push(() async {
      handle.close();
      return true;
    });
    handle.phase.addListener(() {
      if (handle.phase.value case ChromeMenuPhase$Closing()) {
        back.pop();
        backdrop?.close();
      }
    });
    unawaited(handle.closed.then((_) => back.pop()));
    if (backdrop != null) {
      unawaited(
        handle.closed.then((_) {
          // A page over the chat took the popup away at once.
          context.mounted && _isShown(context)
              ? backdrop.close()
              : backdrop.cancel();
        }),
      );
    }
    // The server knows better than the counts how many there are.
    void fit() {
      final count = list.state.data.expected;
      if (ReactorsList.heightOf(count) != ReactorsList.heightOf(expected)) {
        list.removeListener(fit);
        handle.replaceEntries(entries(count));
      }
    }

    list
      ..addListener(fit)
      ..load().ignore();
    unawaited(handle.closed.then((_) => list.dispose()));
    return handle;
  }

  /// Whether the page the popup is over is still the one on top. The route
  /// is asked itself: a page just pushed has not been built yet.
  static bool _isShown(BuildContext context) =>
      ModalRoute.of(context)?.isCurrent ?? true;

  /// The picture on the [chip] of [reaction], where a phone draws it.
  static Rect _pictureOf(
    Reaction reaction,
    Rect chip,
    ReactionChipMetrics metrics,
    TextDirection direction,
  ) {
    final inset = metrics.start + metrics.box / 2;
    final extent = switch (reaction) {
      Reaction$Emoji() => metrics.picture,
      Reaction$Custom() => metrics.customPicture,
    };
    return Rect.fromCenter(
      center: Offset(switch (direction) {
        TextDirection.ltr => chip.left + inset,
        TextDirection.rtl => chip.right - inset,
      }, chip.center.dy),
      width: extent,
      height: extent,
    );
  }
}
