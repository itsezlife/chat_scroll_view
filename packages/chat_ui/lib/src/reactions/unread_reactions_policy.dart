import 'dart:ui';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ReactionChipPolicy,
        ReactionChipPolicy$Desktop,
        ReactionChipPolicy$Mobile;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// When a row's unread reactions count as seen, and which of them play their
/// effect, by the platform family.
///
/// | | phone | desktop |
/// | --- | --- | --- |
/// | seen | the row's top is past the top edge and its bottom, less 16, above the bottom one | the row's top is between the edges |
/// | plays | the newest one's | each reaction's |
/// | one that came while the row was in view | plays 200 ms later | plays at once |
@immutable
sealed class UnreadReactionsPolicy {
  const UnreadReactionsPolicy._();

  /// The policy that goes with a chat's chips.
  factory UnreadReactionsPolicy.of(ReactionChipPolicy chips) => switch (chips) {
    ReactionChipPolicy$Mobile() => const UnreadReactionsPolicy.mobile(),
    ReactionChipPolicy$Desktop() => const UnreadReactionsPolicy.desktop(),
  };

  /// A phone's.
  const factory UnreadReactionsPolicy.mobile() = UnreadReactionsPolicy$Mobile;

  /// A desktop's.
  const factory UnreadReactionsPolicy.desktop() = UnreadReactionsPolicy$Desktop;

  /// Whether a chips row at [row] is seen in [clip], what the chat shows of
  /// itself.
  bool sees(Rect row, Rect clip);

  /// The reactions of [unread] (the oldest first, at least one) that play.
  List<Reaction> effectsOf(List<Reactor> unread);

  /// How long the effect waits when the row was in view before its reaction
  /// came: the chip appears first.
  Duration get arrivalDelay;
}

/// A phone's.
final class UnreadReactionsPolicy$Mobile extends UnreadReactionsPolicy {
  /// The phone rule.
  const UnreadReactionsPolicy$Mobile() : super._();

  /// How much of the row may still be under the bottom edge.
  static const double slack = 16;

  @override
  bool sees(Rect row, Rect clip) =>
      row.top > clip.top && row.bottom - slack < clip.bottom;

  @override
  List<Reaction> effectsOf(List<Reactor> unread) => [unread.last.reaction];

  @override
  Duration get arrivalDelay => const Duration(milliseconds: 200);
}

/// A desktop's.
final class UnreadReactionsPolicy$Desktop extends UnreadReactionsPolicy {
  /// The desktop rule.
  const UnreadReactionsPolicy$Desktop() : super._();

  @override
  bool sees(Rect row, Rect clip) =>
      row.top >= clip.top && row.top < clip.bottom;

  @override
  List<Reaction> effectsOf(List<Reactor> unread) => [
    ...{for (final Reactor(:reaction) in unread) reaction},
  ];

  @override
  Duration get arrivalDelay => Duration.zero;
}
