import 'package:chat_scroll_view/chat_scroll_view.dart' show ReactionChipPerson;
import 'package:chat_ui/src/reactions/reaction_chips.dart'
    show ReactionPersonBuilder;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext, Curves, MediaQuery;

/// How the host shows who reacted: their names and pictures, and the
/// reactions' own pictures.
@immutable
final class ReactorPeople {
  /// People named by [nameOf], pictured by [personBuilder], with the
  /// reactions of [set].
  const ReactorPeople({
    required this.nameOf,
    required this.personBuilder,
    required this.set,
    this.now = DateTime.now,
  });

  /// A person's name.
  final String Function(ReactionChipPerson person) nameOf;

  /// A person's round picture.
  final ReactionPersonBuilder personBuilder;

  /// Names each reaction's content.
  final ReactionSet set;

  /// The clock the dates are told by.
  final DateTime Function() now;

  /// When [date] was, in the words of [context]'s strings: today and
  /// yesterday by name, within a year by the day and month, else in full.
  String dateOf(BuildContext context, DateTime date) {
    final words = ChromeStringsScope.reactionOf(context);
    final formats = ChromeStringsScope.chatListOf(context);
    final local = date.toLocal();
    final today = now().toLocal();
    final time = formats.time(
      local,
      use24h: MediaQuery.maybeAlwaysUse24HourFormatOf(context) ?? true,
    );
    bool isDay(int back) =>
        DateTime(today.year, today.month, today.day - back) ==
        DateTime(local.year, local.month, local.day);
    return switch (today.difference(local).abs()) {
      _ when isDay(0) => words.todayAt(time),
      _ when isDay(1) => words.yesterdayAt(time),
      < const Duration(days: 365) => words.dateAt(
        formats.dayMonth(local),
        time,
      ),
      _ => words.dateAt(formats.fullDate(local), time),
    };
  }
}

/// The timings of the reactors' page and popup.
abstract final class ReactorsTiming {
  /// The list in place of its stand-in: 150 ms.
  static const MotionSpec loaded = MotionSpec(
    Duration(milliseconds: 150),
    Curves.ease,
  );

  /// A tab's page coming in at a tap, and its tab going to the middle:
  /// 150 ms.
  static const MotionSpec tab = MotionSpec(
    Duration(milliseconds: 150),
    Curves.ease,
  );

  /// The page's height going to another tab's: 240 ms, ease in out.
  static const MotionSpec height = MotionSpec(
    Duration(milliseconds: 240),
    Curves.easeInOutQuad,
  );
}
