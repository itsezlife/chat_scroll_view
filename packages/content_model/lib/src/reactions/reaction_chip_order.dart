import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:content_model/src/reactions/reaction.dart';
import 'package:content_model/src/sync/chat_summary.dart';

/// The order a message's reaction chips are drawn in. The device's own: the
/// server's order only breaks ties between chips never drawn.
///
/// | Chat | Order |
/// | --- | --- |
/// | direct | the user's own first, in the order chosen; then the place last drawn |
/// | group, channel | the higher count first; ties by the place last drawn |
///
/// A chip never drawn goes after the drawn ones it ties with, so a chip
/// keeps its place across updates.
abstract final class ReactionChipOrder {
  /// The entries of [effective] in the order to draw them in a chat of
  /// [kind], [lastDrawn] being the message's previous order (empty the first
  /// time).
  static List<ReactionCount> of(
    MessageReactions effective, {
    required ChatKind kind,
    List<Reaction> lastDrawn = const [],
  }) {
    final counts = effective.counts;
    // Every place differs, so the order never depends on the sort being
    // stable.
    final places = {
      for (final (index, entry) in counts.indexed)
        entry.reaction: switch (lastDrawn.indexOf(entry.reaction)) {
          -1 => lastDrawn.length + index,
          final drawn => drawn,
        },
    };
    int byPlace(ReactionCount a, ReactionCount b) =>
        places[a.reaction]!.compareTo(places[b.reaction]!);
    return [...counts]..sort(switch (kind) {
      ChatKind.direct => (a, b) => switch ((a.chosenOrder, b.chosenOrder)) {
        (final a?, final b?) when a != b => a.compareTo(b),
        (_?, null) => -1,
        (null, _?) => 1,
        _ => byPlace(a, b),
      },
      ChatKind.group || ChatKind.channel => (a, b) => switch (b.count.compareTo(
        a.count,
      )) {
        0 => byPlace(a, b),
        final byCount => byCount,
      },
    });
  }
}
