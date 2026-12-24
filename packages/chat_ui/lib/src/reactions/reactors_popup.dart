import 'dart:async';

import 'package:chat_ui/src/reactions/reactors_controller.dart';
import 'package:chat_ui/src/reactions/reactors_list.dart';
import 'package:chat_ui/src/reactions/reactors_people.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart';

/// Who chose one reaction, in a popup from its chip: a long press on a
/// phone, a secondary click on a desktop. No tabs, no way back: the chip
/// said which reaction.
abstract final class ReactorsPopup {
  /// The popup's width.
  static const double width = 240;

  /// The room above and below the list.
  static const double padding = 8;

  /// How far the popup starts before its chip.
  static const double startOffset = 28;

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
    final height = ReactorsList.heightOf(expected) + 2 * padding;
    final screen = MediaQuery.sizeOf(context).height;
    final above = height < screen / 2 && chip.center.dy > screen / 2;
    final phone = switch (defaultTargetPlatform) {
      _ when kIsWeb => ChromeInputClass.of(context).isTouch,
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => false,
    };
    final rtl = Directionality.of(context) == TextDirection.rtl;
    late final ChromeMenuHandle handle;
    List<ChromeMenuEntry> entries(int count) => [
      ChromeMenuEntry.custom(
        height: ReactorsList.heightOf(count),
        minWidth: width,
        builder: (context, menu) => ReactorsList(
          reactors: reactors,
          controller: list,
          people: people,
          showsReaction: false,
          onOpenUser: (reactor) {
            menu.close();
            onOpenUser(reactor);
          },
        ),
      ),
    ];
    handle = ChromeMenu.show(
      context,
      anchor: chip.shift(Offset(rtl ? startOffset : -startOffset, 0)),
      look: ClassicMenuLook(
        style: ChromeMenuStyle.standard.copyWith(
          minWidth: width,
          maxWidth: width,
          verticalPadding: padding,
        ),
        motion: phone ? const AppearMotion.zoom() : const AppearMotion.grow(),
        dim: phone ? 0.2 : 0,
      ),
      placement: ChromeMenuPlacement(
        side: above ? ChromeMenuSide.above : ChromeMenuSide.below,
        align: ChromeMenuAlign.start,
      ),
      entries: entries(expected),
    );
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
}
