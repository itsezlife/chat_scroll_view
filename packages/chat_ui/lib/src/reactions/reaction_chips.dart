import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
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
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' show MaterialLocalizations;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A long press on the chip of [reaction], [chip] its rectangle on the
/// screen.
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
/// of its own.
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
    this.onPressed,
    this.onLongPress,
    super.key,
  });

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

  /// Called for each press on a chip. Null leaves the press to the message
  /// (while messages are being selected).
  final ValueChanged<Reaction>? onPressed;

  /// Called for a long press on a chip; null leaves it to the message.
  final ReactionChipLongPress? onLongPress;

  /// The key of the chip of [reaction].
  static ValueKey<Reaction> chipKey(Reaction reaction) => ValueKey(reaction);

  @override
  State<ReactionChips> createState() => _ReactionChipsState();
}

class _ReactionChipsState extends State<ReactionChips> {
  List<ReactionChipForm> _forms = const [];
  ReactionChipPolicy? _policy;
  TextStyle? _style;
  late double Function(String text) _countWidth;

  void _order(ReactionChipPolicy policy) => _forms = ReactionChipForm.of(
    widget.reactions,
    kind: widget.kind,
    policy: policy,
    lastDrawn: [for (final form in _forms) form.reaction],
  );

  @override
  void didUpdateWidget(ReactionChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_policy case final policy?
        when oldWidget.reactions != widget.reactions ||
            oldWidget.kind != widget.kind) {
      _order(policy);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final policy = ReactionChipsGeometry.policyOf(context);
    if (policy != _policy) {
      _policy = policy;
      _order(policy);
    }
    final style = ReactionChipsGeometry.countStyleOf(context, policy.metrics);
    if (style != _style) {
      _style = style;
      _countWidth = ReactionChipsGeometry.countMeasureOf(style);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_forms.isEmpty) return const SizedBox.shrink();
    final policy = _policy!;
    final inBubble = policy.inBubble(widget.message);
    final tokens = ChromeThemeScope.reactionChipOf(context);
    final colors = switch (policy) {
      ReactionChipPolicy$Mobile() => tokens.phone,
      ReactionChipPolicy$Desktop() => tokens.desktop,
    }.of(own: widget.own, outside: !inBubble);
    return _ChipRow(
      forms: _forms,
      policy: policy,
      countWidth: _countWidth,
      inBubble: inBubble,
      textDirection: Directionality.of(context),
      children: [
        for (final form in _forms)
          _Chip(
            key: ReactionChips.chipKey(form.reaction),
            form: form,
            policy: policy,
            countStyle: _style!,
            countWidth: _countWidth,
            colors: colors,
            row: widget,
          ),
        ?widget.time,
      ],
    );
  }
}

/// The chips' lines by [ReactionChipLayout], and the time after them. The
/// row says where the last line ends, for a time the bubble packs.
class _ChipRow extends MultiChildRenderObjectWidget {
  const _ChipRow({
    required this.forms,
    required this.policy,
    required this.countWidth,
    required this.inBubble,
    required this.textDirection,
    required super.children,
  });

  final List<ReactionChipForm> forms;
  final ReactionChipPolicy policy;
  final double Function(String text) countWidth;
  final bool inBubble;
  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderChipRow(this);

  @override
  void updateRenderObject(BuildContext context, _RenderChipRow renderObject) =>
      renderObject.row = this;
}

class _ChipRowParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderChipRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ChipRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ChipRowParentData>
    implements ChatMessageLastLine {
  _RenderChipRow(this._row);

  _ChipRow _row;
  set row(_ChipRow value) {
    final old = _row;
    _row = value;
    if (old.forms != value.forms ||
        old.policy != value.policy ||
        old.countWidth != value.countWidth ||
        old.inBubble != value.inBubble ||
        old.textDirection != value.textDirection) {
      markNeedsLayout();
    }
  }

  @override
  double lastLineEnd = 0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ChipRowParentData) {
      child.parentData = _ChipRowParentData();
    }
  }

  // The child after the last chip, if any.
  RenderBox? get _time => childCount > _row.forms.length ? lastChild : null;

  ReactionChipLayout _layoutIn(BoxConstraints constraints, Size time) =>
      ReactionChipLayout.of(
        _row.forms,
        policy: _row.policy,
        maxWidth: constraints.maxWidth,
        minWidth: constraints.minWidth,
        countWidth: _row.countWidth,
        time: time,
        textDirection: _row.textDirection,
        inBubble: _row.inBubble,
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _layoutIn(
      constraints,
      _time?.getDryLayout(constraints.loosen()) ?? Size.zero,
    ).size,
  );

  @override
  void performLayout() {
    final time = _time;
    time?.layout(constraints.loosen(), parentUsesSize: true);
    final layout = _layoutIn(constraints, time?.size ?? Size.zero);
    var child = firstChild;
    for (final ReactionChipBox(:rect) in layout.chips) {
      child!.layout(BoxConstraints.tight(rect.size));
      final data = child.parentData! as _ChipRowParentData
        ..offset = rect.topLeft;
      child = data.nextSibling;
    }
    if (time != null) {
      (time.parentData! as _ChipRowParentData).offset =
          layout.time ?? Offset.zero;
    }
    lastLineEnd = layout.lastLineEnd;
    size = constraints.constrain(layout.size);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.form,
    required this.policy,
    required this.countStyle,
    required this.countWidth,
    required this.colors,
    required this.row,
    super.key,
  });

  final ReactionChipForm form;
  final ReactionChipPolicy policy;
  final TextStyle countStyle;
  final double Function(String text) countWidth;
  final ReactionChipColors colors;

  /// The chips' widget, for what the host gave them.
  final ReactionChips row;

  @override
  Widget build(BuildContext context) {
    final ReactionChipForm(:reaction, :mine, :count) = form;
    final box = ReactionChipLayout.of(
      [form],
      policy: policy,
      maxWidth: double.infinity,
      countWidth: countWidth,
      textDirection: Directionality.of(context),
      inBubble: false,
    ).chips.single;
    final ink = mine ? colors.chosenText : colors.text;
    final corners = BorderRadius.circular(policy.metrics.height / 2);
    final press = switch (row.onPressed) {
      final onPressed? => () => onPressed(reaction),
      null => null,
    };
    final hold = switch (row.onLongPress) {
      final onLongPress? => () {
        final render = context.findRenderObject()! as RenderBox;
        onLongPress(
          reaction,
          MatrixUtils.transformRect(
            render.getTransformTo(null),
            Offset.zero & render.size,
          ),
        );
      },
      null => null,
    };
    final alpha = switch (policy) {
      ReactionChipPolicy$Mobile() => 0.16,
      ReactionChipPolicy$Desktop() => 25 / 255,
    };
    final chip = Semantics(
      container: true,
      button: true,
      toggled: mine,
      label: ChromeStringsScope.semanticsOf(context).reactionChip(
        switch (reaction) {
          Reaction$Emoji(:final emoji) => emoji,
          Reaction$Custom() => null,
        },
        count,
        mine: mine,
      ),
      onTap: press,
      onLongPress: hold,
      excludeSemantics: true,
      child: ChatMessageTapBarrier(
        enabled: press != null,
        child: GestureDetector(
          onLongPress: hold,
          child: ChromeInk(
            color: ink.withValues(alpha: alpha),
            borderRadius: corners,
            onTap: press,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: mine ? colors.chosenFill : colors.fill,
                borderRadius: corners,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  _picture(box),
                  ...switch (form) {
                    ReactionChipForm$Count() => [_count(box, ink)],
                    ReactionChipForm$Pictures(:final people) => [
                      for (var i = people.length - 1; i >= 0; i--)
                        _person(context, box, people[i], i),
                    ],
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!policy.showsExactCount ||
        !policy.shortens(count) ||
        form is! ReactionChipForm$Count ||
        Overlay.maybeOf(context) == null) {
      return chip;
    }
    return RawTooltip(
      // The label says the exact count already.
      semanticsTooltip: null,
      triggerMode: TooltipTriggerMode.manual,
      tooltipBuilder: (context, animation) => FadeTransition(
        opacity: animation,
        child: ChromeTooltip(
          text:
              Localizations.of<MaterialLocalizations>(
                context,
                MaterialLocalizations,
              )?.formatDecimal(count) ??
              '$count',
        ),
      ),
      child: chip,
    );
  }

  Widget _picture(ReactionChipBox box) {
    final reaction = form.reaction;
    final custom = reaction is Reaction$Custom;
    final rect = switch (ReactionPicture.contentOf(reaction, row.set)) {
      // A glyph has no margin of its own.
      ContentKey$Unicode() => box.box,
      _ => box.picture,
    };
    final picture = ReactionPicture(
      reaction: reaction,
      set: row.set,
      extent: rect.width,
      animate: true,
    );
    return Positioned.fromRect(
      rect: rect,
      child: custom
          ? ClipRRect(
              borderRadius: BorderRadius.circular(policy.metrics.customCorner),
              child: picture,
            )
          : picture,
    );
  }

  Widget _count(ReactionChipBox box, Color ink) => Positioned.fromRect(
    rect: box.count!,
    child: Center(
      child: Text(
        policy.countText(form.count),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
        style: countStyle.copyWith(color: ink),
      ),
    ),
  );

  Widget _person(
    BuildContext context,
    ReactionChipBox box,
    ReactionChipPerson person,
    int index,
  ) {
    final rect = box.people[index];
    final picture = ClipOval(
      child: row.personBuilder(context, person, rect.width),
    );
    final ring = policy.metrics.personRing;
    return Positioned.fromRect(
      key: ValueKey(person),
      rect: rect,
      child: index == 0 || ring == 0
          ? picture
          : ClipPath(
              clipper: _RingClipper(
                // The picture over this one, in this one's coordinates.
                over: box.people[index - 1].shift(-rect.topLeft).inflate(ring),
              ),
              child: picture,
            ),
    );
  }
}

/// Cuts the picture [over] this one, its ring included, out of it.
class _RingClipper extends CustomClipper<Path> {
  const _RingClipper({required this.over});

  final Rect over;

  @override
  Path getClip(Size size) => Path.combine(
    PathOperation.difference,
    Path()..addRect(Offset.zero & size),
    Path()..addOval(over),
  );

  @override
  bool shouldReclip(_RingClipper oldClipper) => oldClipper.over != over;
}
