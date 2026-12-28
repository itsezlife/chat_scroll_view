import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ReactionChipBox,
        ReactionChipForm,
        ReactionChipLayout,
        ReactionChipMetrics,
        ReactionChipPolicy,
        ReactionMessageKind;
import 'package:chat_ui/src/reactions/reaction_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where a message's reaction chips go, answered under a context before the
/// row is laid out: for a host that places the row by geometry of its own (a
/// message without a bubble). `ReactionChips` lays itself out the same.
@immutable
final class ReactionChipsGeometry {
  const ReactionChipsGeometry._(this.forms, this._layout);

  /// The row of [reactions] under a [message] in a chat of [kind], at most
  /// [maxWidth] wide.
  ///
  /// [time] is the size of a time that follows the chips.
  ///
  /// [lastDrawn] is the order the row last had ([drawn] of the geometry
  /// before), which breaks the ties of a new one.
  factory ReactionChipsGeometry.of(
    BuildContext context,
    MessageReactions reactions, {
    required ChatKind kind,
    required ReactionMessageKind message,
    required double maxWidth,
    List<Reaction> lastDrawn = const [],
    Size time = Size.zero,
  }) {
    final policy = policyOf(context);
    final forms = ReactionChipForm.of(
      reactions,
      kind: kind,
      policy: policy,
      lastDrawn: lastDrawn,
    );
    return ReactionChipsGeometry._(
      forms,
      ReactionChipLayout.of(
        forms,
        policy: policy,
        maxWidth: maxWidth,
        time: time,
        countWidth: countMeasureOf(countStyleOf(context, policy.metrics)),
        textDirection: Directionality.of(context),
        inBubble: policy.inBubble(message),
      ),
    );
  }

  /// The family of chips [context]'s window draws: the platform's; on the
  /// web, by the window's width and input classes. Its measures are the
  /// host's ([ReactionStyleScope]).
  static ReactionChipPolicy policyOf(BuildContext context) =>
      ReactionStyleScope.of(context).chipsOf(
        ReactionChipPolicy.forPlatform(
          compactWidth: kIsWeb && ChromeWidthClass.of(context).isCompact,
          touch: kIsWeb && ChromeInputClass.of(context).isTouch,
        ),
      );

  /// A count's style, without its colour.
  static TextStyle countStyleOf(
    BuildContext context,
    ReactionChipMetrics metrics,
  ) => ChromeTypography.of(context).copyWith(
    fontSize: metrics.countFontSize,
    fontWeight: metrics.countFontWeight,
  );

  /// Measures counts in [style], each text once.
  static double Function(String text) countMeasureOf(TextStyle style) {
    final widths = <String, double>{};
    return (text) => widths[text] ??= () {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }();
  }

  /// What each chip shows, in the order drawn.
  final List<ReactionChipForm> forms;

  final ReactionChipLayout _layout;

  /// The order drawn, for the next geometry of the same message.
  List<Reaction> get drawn => [for (final form in forms) form.reaction];

  /// The row's size.
  Size get size => _layout.size;

  /// Each chip's rectangle in the row, in the order drawn.
  List<Rect> get chips => [
    for (final ReactionChipBox(:rect) in _layout.chips) rect,
  ];
}
