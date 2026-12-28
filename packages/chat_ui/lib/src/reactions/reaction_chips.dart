import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatMessageChangeParams,
        ChatMessageLastLine,
        ChatMessageTapBarrier,
        ReactionChipBox,
        ReactionChipForm,
        ReactionChipForm$Count,
        ReactionChipForm$Pictures,
        ReactionChipLayout,
        ReactionChipPerson,
        ReactionChipPolicy,
        ReactionChipPolicy$Desktop,
        ReactionChipPolicy$Mobile,
        ReactionMessageKind;
import 'package:chat_ui/src/reactions/reaction_activated_picture.dart';
import 'package:chat_ui/src/reactions/reaction_chip_body.dart';
import 'package:chat_ui/src/reactions/reaction_chip_change.dart';
import 'package:chat_ui/src/reactions/reaction_chip_frame.dart';
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chat_ui/src/reactions/reaction_flight.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chat_ui/src/reactions/reaction_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart' show MaterialLocalizations;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

part 'reaction_chips_chip.dart';
part 'reaction_chips_row.dart';

/// A long press or a secondary click on the chip of [reaction], [chip] its
/// rectangle on the screen.
typedef ReactionChipLongPress = void Function(Reaction reaction, Rect chip);

/// The round picture of [person], [size] across, on a chip that shows who
/// reacted.
typedef ReactionPersonBuilder =
    Widget Function(
      BuildContext context,
      ReactionChipPerson person,
      double size,
    );

/// A message's reactions under it: a chip per reaction, its picture and its
/// count or the pictures of who chose it, the user's own in the chosen
/// colours, wrapping at the width given.
///
/// It draws the effective reactions it is given (the server's picture with
/// the user's pending choice over it) and changes nothing itself: a press is
/// reported, and what it does is the host's (`ReactionTap`). A press is not
/// guarded: each one of a burst is reported, and the host sends the last set
/// once.
///
/// The host says what the message is ([kind], [message], [own]); the chips'
/// forms, places and measures follow from the platform's
/// [ReactionChipPolicy], the colours from the theme's `ReactionChipTokens`.
/// The row keeps the order it last drew, so give each message's row a state
/// of its own, and keep it mounted with no reactions: the first chip then
/// appears and the last one leaves.
///
/// On a phone a change runs with the message's own ([ChatMessageChangeParams]
/// `duration` and `curve`): a new chip scales and fades in, one that goes
/// scales and fades out where it was, the others move, the chosen colours
/// blend, counts roll. On a desktop, and under an instant motion speed, a
/// change is one frame ([animatesIn]). The row takes its final size at once,
/// for a bubble that changes with it
/// (`ChatMessageChangeTransition.boundsIdentity`), or grows and shrinks
/// itself when it [resizes].
///
/// Given the chat's [flight], each chip is a landing place of its message's
/// runs: a new chip of the user's leaves its picture out until the one on
/// its way lands; on a desktop its pill grows with the way from a circle,
/// and a chip that was there takes the chosen colours at the landing.
///
/// As a run lands, or plays in place, the chip's picture plays what the
/// reaction does once (`ReactionRole.activate`), past the chip's own edges
/// (`ReactionActivationMotion`).
///
/// A mouse press on a chip is not a press on the message
/// ([ChatMessageTapBarrier]).
class ReactionChips extends StatefulWidget {
  /// The chips of [reactions].
  const ReactionChips({
    required this.reactions,
    required this.set,
    required this.kind,
    required this.message,
    required this.own,
    required this.personBuilder,
    this.time,
    this.padding = EdgeInsetsDirectional.zero,
    this.resizes = false,
    this.onPressed,
    this.onLongPress,
    this.flight,
    this.messageId,
    super.key,
  }) : assert(
         flight == null || messageId != null,
         'a flight finds its chips by the message',
       );

  /// The message's effective reactions.
  final MessageReactions reactions;

  /// What a reaction is drawn with: its still content, or the emoji's own
  /// glyph without one.
  final ReactionSet set;

  /// The kind of the message's chat, which orders the chips and says whether
  /// they count.
  final ChatKind kind;

  /// What the message is: with the platform it says whether the chips are in
  /// its bubble.
  final ReactionMessageKind message;

  /// Whether the message is the user's.
  final bool own;

  /// Draws who reacted.
  final ReactionPersonBuilder personBuilder;

  /// The message's time, after the last chip or on a line of its own; null
  /// where the bubble packs it itself ([ChatMessageLastLine]).
  final Widget? time;

  /// The room around the chips; none without chips.
  final EdgeInsetsDirectional padding;

  /// Whether the row's own size goes to a new one along the change, for a
  /// host that takes the row's size as it is.
  final bool resizes;

  /// Called for each press on a chip. Null leaves the press to the message
  /// (while messages are being selected).
  final ValueChanged<Reaction>? onPressed;

  /// Called for a long press or a secondary click on a chip; null leaves
  /// both to the message.
  final ReactionChipLongPress? onLongPress;

  /// The chat's flight, whose runs land at the chips; null for none.
  final ReactionFlight? flight;

  /// The message's id, by which [flight] finds its chips.
  final int? messageId;

  /// The key of the chip of [reaction].
  static ValueKey<Reaction> chipKey(Reaction reaction) => ValueKey(reaction);

  /// Whether a change of the chips runs under [context], for a host whose
  /// bubble changes with them.
  static bool animatesIn(BuildContext context) =>
      ReactionChipsGeometry.policyOf(context).animates &&
      !ChromeMotionScope.of(context).speed.isInstant;

  /// How long a change of the chips runs under [context]; zero where it is
  /// one frame ([animatesIn]).
  static Duration changeTimeIn(BuildContext context) =>
      animatesIn(context) ? ChatMessageChangeParams.duration : Duration.zero;

  @override
  State<ReactionChips> createState() => _ReactionChipsState();
}

class _ReactionChipsState extends State<ReactionChips>
    with SingleTickerProviderStateMixin {
  /// Made by the first change that runs: most rows have none while shown.
  AnimationController? _controller;
  Animation<double> _progress = kAlwaysCompleteAnimation;

  /// How many changes ran: each starts the row from what it has drawn.
  int _change = 0;

  List<ReactionChipForm> _forms = const [];
  List<ReactionChipChange> _chips = const [];
  ReactionChipPolicy? _policy;
  TextStyle? _style;
  late double Function(String text) _countWidth;

  List<ReactionChipForm> _formsFor(ReactionChipPolicy policy) =>
      ReactionChipForm.of(
        widget.reactions,
        kind: widget.kind,
        policy: policy,
        lastDrawn: [for (final form in _forms) form.reaction],
      );

  ReactionChipBox _boxOf(ReactionChipForm form) => ReactionChipLayout.of(
    [form],
    policy: _policy!,
    maxWidth: double.infinity,
    countWidth: _countWidth,
    inBubble: false,
  ).chips.single;

  void _rest() => _chips = [
    for (final form in _forms) ReactionChipChange.still(form, _boxOf(form)),
  ];

  @override
  void didUpdateWidget(ReactionChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    final policy = _policy!;
    if (oldWidget.reactions == widget.reactions &&
        oldWidget.kind == widget.kind) {
      return;
    }
    final forms = _formsFor(policy);
    if (listEquals(forms, _forms)) return;
    _forms = forms;
    if (!ReactionChips.animatesIn(context)) {
      _controller?.value = 1;
      _rest();
      return;
    }
    _chips = ReactionChipChange.next(
      _chips,
      forms,
      progress: _progress.value,
      boxOf: _boxOf,
    );
    _change++;
    if (_controller == null) {
      final controller = _controller = AnimationController(
        vsync: this,
        duration: ChatMessageChangeParams.duration,
      )..addStatusListener(_onStatus);
      _progress = controller.drive(
        CurveTween(curve: ChatMessageChangeParams.curve),
      );
    }
    _controller!.forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    // What left is let go.
    setState(_rest);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final policy = ReactionChipsGeometry.policyOf(context);
    final style = ReactionChipsGeometry.countStyleOf(context, policy.metrics);
    if (policy == _policy && style == _style) return;
    if (style != _style) {
      _style = style;
      _countWidth = ReactionChipsGeometry.countMeasureOf(style);
    }
    _policy = policy;
    _forms = _formsFor(policy);
    _rest();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_chips.isEmpty) return const SizedBox.shrink();
    final policy = _policy!;
    final inBubble = policy.inBubble(widget.message);
    final tokens = ChromeThemeScope.reactionChipOf(context);
    final colors = switch (policy) {
      ReactionChipPolicy$Mobile() => tokens.phone,
      ReactionChipPolicy$Desktop() => tokens.desktop,
    }.of(own: widget.own, outside: !inBubble);
    return _ChipRow(
      forms: _forms,
      leaving: _chips.length - _forms.length,
      change: _change,
      progress: _progress,
      resizes: widget.resizes,
      padding: widget.padding,
      policy: policy,
      countWidth: _countWidth,
      inBubble: inBubble,
      textDirection: Directionality.of(context),
      children: [
        for (final chip in _chips)
          _Chip(
            key: ReactionChips.chipKey(chip.reaction),
            chip: chip,
            progress: _progress,
            policy: policy,
            countStyle: _style!,
            colors: colors,
            row: widget,
          ),
        if (_forms.isNotEmpty) ?widget.time,
      ],
    );
  }
}
