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
import 'package:chat_ui/src/reactions/reaction_chip_change.dart';
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chat_ui/src/reactions/reaction_flight.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart' show MaterialLocalizations;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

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

/// The chips' lines by [ReactionChipLayout], then the chips that leave,
/// each where it was, and the time. The row says where the last line ends,
/// for a time the bubble packs.
class _ChipRow extends MultiChildRenderObjectWidget {
  const _ChipRow({
    required this.forms,
    required this.leaving,
    required this.change,
    required this.progress,
    required this.resizes,
    required this.padding,
    required this.policy,
    required this.countWidth,
    required this.inBubble,
    required this.textDirection,
    required super.children,
  });

  final List<ReactionChipForm> forms;
  final int leaving;
  final int change;
  final Animation<double> progress;
  final bool resizes;
  final EdgeInsetsDirectional padding;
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

class _ChipRowParentData extends ContainerBoxParentData<RenderBox> {
  /// Where the child is drawn, from the row's start edge; null before its
  /// first layout.
  Rect? drawn;

  /// Where it was when the change came; null for a child new in it.
  Rect? from;
}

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
    if (old.progress != value.progress && attached) {
      old.progress.removeListener(markNeedsLayout);
      value.progress.addListener(markNeedsLayout);
    }
    if (old.forms != value.forms ||
        old.leaving != value.leaving ||
        old.change != value.change ||
        old.resizes != value.resizes ||
        old.padding != value.padding ||
        old.policy != value.policy ||
        old.countWidth != value.countWidth ||
        old.inBubble != value.inBubble ||
        old.textDirection != value.textDirection) {
      markNeedsLayout();
    }
  }

  /// The change the children's `from` belong to.
  int? _seen;
  Size? _drawnSize;
  Size? _fromSize;

  @override
  double? lastLineEnd;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _row.progress.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _row.progress.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ChipRowParentData) {
      child.parentData = _ChipRowParentData();
    }
  }

  int get _chipCount => _row.forms.length + _row.leaving;

  // The child after the last chip, if any.
  RenderBox? get _time => childCount > _chipCount ? lastChild : null;

  EdgeInsets get _padding => _row.padding.resolve(_row.textDirection);

  BoxConstraints _inner(BoxConstraints constraints) =>
      constraints.deflate(_padding);

  ReactionChipLayout _layoutIn(BoxConstraints inner, Size time) =>
      ReactionChipLayout.of(
        _row.forms,
        policy: _row.policy,
        maxWidth: inner.maxWidth,
        minWidth: inner.minWidth,
        countWidth: _row.countWidth,
        time: time,
        textDirection: _row.textDirection,
        inBubble: _row.inBubble,
      );

  // The row's size at the end of the change.
  Size _targetOf(ReactionChipLayout layout) =>
      layout.chips.isEmpty ? Size.zero : _padding.inflateSize(layout.size);

  // The row's size now. One that had no chips grows in height alone.
  Size _sizeNow(Size target) => switch (_fromSize) {
    final from? when _row.resizes => Size.lerp(
      Size(from.width == 0 ? target.width : from.width, from.height),
      Size(target.width == 0 ? from.width : target.width, target.height),
      _row.progress.value,
    )!,
    _ => target,
  };

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = _inner(constraints);
    final layout = _layoutIn(
      inner,
      _time?.getDryLayout(inner.loosen()) ?? Size.zero,
    );
    return constraints.constrain(_sizeNow(_targetOf(layout)));
  }

  @override
  void performLayout() {
    final progress = _row.progress.value;
    if (_seen != _row.change) {
      // A row made by the change itself comes from nothing.
      _fromSize = _seen == null && progress >= 1
          ? null
          : _drawnSize ?? Size.zero;
      _seen = _row.change;
      for (var child = firstChild; child != null; child = childAfter(child)) {
        final data = child.parentData! as _ChipRowParentData;
        data.from = data.drawn;
      }
    }

    final padding = _padding;
    final inner = _inner(constraints);
    final time = _time;
    time?.layout(inner.loosen(), parentUsesSize: true);
    final layout = _layoutIn(inner, time?.size ?? Size.zero);
    final target = _targetOf(layout);
    size = constraints.constrain(_sizeNow(target));
    _drawnSize = size;

    // Places count from the row's start edge, which holds still while a
    // mirrored row changes its width.
    final mirrored = _row.textDirection == TextDirection.rtl;
    Rect fromStart(Rect rect) {
      final placed = rect.shift(padding.topLeft);
      return mirrored
          ? Rect.fromLTWH(
              target.width - placed.right,
              placed.top,
              placed.width,
              placed.height,
            )
          : placed;
    }

    void place(RenderBox child, Rect? to, {required bool isTime}) {
      final data = child.parentData! as _ChipRowParentData;
      final rect = switch ((data.from, to)) {
        (final from?, final to?) => Rect.lerp(from, to, progress)!,
        (final rect?, null) || (null, final rect?) => rect,
        (null, null) => Rect.zero,
      };
      data.drawn = rect;
      // A time has its own size; a chip takes its place's.
      final width = isTime ? child.size.width : rect.width;
      if (!isTime) child.layout(BoxConstraints.tight(rect.size));
      data.offset = Offset(
        mirrored ? size.width - rect.left - width : rect.left,
        rect.top,
      );
    }

    var child = firstChild;
    for (var index = 0; index < _chipCount; index++) {
      final to = index < layout.chips.length
          ? fromStart(layout.chips[index].rect)
          : null;
      place(child!, to, isTime: false);
      child = childAfter(child);
    }
    if (time != null) {
      place(
        time,
        fromStart((layout.time ?? Offset.zero) & time.size),
        isTime: true,
      );
    }
    lastLineEnd = layout.chips.isEmpty
        ? null
        : padding.left + layout.lastLineEnd;
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle();

  @override
  void paint(PaintingContext context, Offset offset) {
    // On the way to a new size the row shows no more than it has room for.
    if (_row.resizes && _row.progress.value < 1) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        defaultPaint,
        oldLayer: _clip.layer,
      );
      return;
    }
    _clip.layer = null;
    defaultPaint(context, offset);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _Chip extends StatefulWidget {
  const _Chip({
    required this.chip,
    required this.progress,
    required this.policy,
    required this.countStyle,
    required this.colors,
    required this.row,
    super.key,
  });

  final ReactionChipChange chip;
  final Animation<double> progress;
  final ReactionChipPolicy policy;
  final TextStyle countStyle;
  final ReactionChipColors colors;

  /// The chips' widget, for what the host gave them.
  final ReactionChips row;

  @override
  State<_Chip> createState() => _ChipState();
}

class _ChipState extends State<_Chip> {
  ReactionChipChange get chip => widget.chip;
  Animation<double> get progress => widget.progress;
  ReactionChipPolicy get policy => widget.policy;
  TextStyle get countStyle => widget.countStyle;
  ReactionChipColors get colors => widget.colors;
  ReactionChips get row => widget.row;

  ReactionFlightTarget? _target;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(_Chip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.row.flight, row.flight) ||
        oldWidget.row.messageId != row.messageId ||
        oldWidget.chip.leaves != chip.leaves) {
      _detach(oldWidget.row.flight);
      _attach();
    }
    _target?.mine = chip.form.mine;
  }

  // Not at the dispose: the frame that takes the chip out is painted first,
  // and a run asks where the chip is as it is painted.
  @override
  void deactivate() {
    _detach(row.flight);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _attach();
  }

  // A chip that leaves is no landing place.
  void _attach() {
    if ((row.flight, row.messageId) case (
      final flight?,
      final message?,
    ) when !chip.leaves) {
      flight.attach(
        _target = ReactionFlightTarget(
          message: message,
          reaction: chip.reaction,
          picture: _pictureOnScreen,
          mine: chip.form.mine,
        ),
      );
    }
  }

  void _detach(ReactionFlight? flight) {
    if (_target case final target?) {
      flight?.detach(target);
      target.dispose();
    }
    _target = null;
  }

  // Of the chip at its place, whatever its own scale is now.
  Rect? _pictureOnScreen() {
    if (!mounted) return null;
    final render = context.findRenderObject();
    if (render is! RenderBox || !render.hasSize || !render.attached) {
      return null;
    }
    final place = _pictureIn(chip.box);
    return MatrixUtils.transformRect(
      render.getTransformTo(null),
      switch (Directionality.of(context)) {
        TextDirection.ltr => place,
        TextDirection.rtl => Rect.fromLTWH(
          render.size.width - place.right,
          place.top,
          place.width,
          place.height,
        ),
      },
    );
  }

  /// The size of a chip, or of a person's picture, that is not there yet.
  static const double _smallest = 0.5;

  /// A chip only the user has chosen is there for the picture on its way;
  /// one with others' reactions keeps its own.
  bool get _isNew => chip.form.mine && chip.form.count == 1;

  /// A phone's chip gives under the finger.
  static const ChromeInkBounce _press = ChromeInkBounce(
    factor: 0.9,
    pressDuration: Duration(milliseconds: 60),
    releaseDuration: Duration(milliseconds: 350),
    releaseCurve: OvershootCurve(5),
  );

  /// The room the count's roll is clipped to on each side of the digits.
  static const double _countMargin = 4;

  @override
  Widget build(BuildContext context) {
    final ReactionChipForm(:reaction, :mine, :count) = chip.form;
    final corners = BorderRadius.circular(policy.metrics.height / 2);
    final press = switch (row.onPressed) {
      final onPressed? when !chip.leaves => () => onPressed(reaction),
      _ => null,
    };
    final hold = switch (row.onLongPress) {
      final onLongPress? when !chip.leaves => () {
        final render = context.findRenderObject()! as RenderBox;
        onLongPress(
          reaction,
          MatrixUtils.transformRect(
            render.getTransformTo(null),
            Offset.zero & render.size,
          ),
        );
      },
      _ => null,
    };
    final alpha = switch (policy) {
      ReactionChipPolicy$Mobile() => 0.16,
      ReactionChipPolicy$Desktop() => 25 / 255,
    };
    final target = Semantics(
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
          onLongPress: switch (hold) {
            final hold? => () {
              ChromeHaptics.longPress().ignore();
              hold();
            },
            null => null,
          },
          onSecondaryTap: hold,
          child: _shown(
            chip.shown,
            AnimatedBuilder(
              animation: Listenable.merge([progress, _target]),
              builder: (context, child) {
                final landing = _target?.value ?? ReactionLanding.none;
                final waits = landing.flying && _isNew;
                final follows = policy.followsFlight;
                final chosen = follows && landing.flying && !_isNew
                    ? 0.0
                    : chip.chosen.at(progress.value);
                final ink = Color.lerp(colors.text, colors.chosenText, chosen)!;
                return ChromeInk(
                  color: ink.withValues(alpha: alpha),
                  borderRadius: corners,
                  scale: switch (policy) {
                    ReactionChipPolicy$Mobile() => _press,
                    ReactionChipPolicy$Desktop() => null,
                  },
                  onTap: press,
                  child: _grown(
                    waits && follows ? landing.progress : 1,
                    color: Color.lerp(colors.fill, colors.chosenFill, chosen)!,
                    corners: corners,
                    children: [
                      if (!waits) _picture(chip.box),
                      ?_count(ink),
                      for (var i = chip.people.length - 1; i >= 0; i--)
                        _person(context, i),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    final counts = switch (chip.form) {
      ReactionChipForm$Count() => true,
      ReactionChipForm$Pictures() => false,
    };
    if (!counts ||
        !policy.showsExactCount ||
        !policy.shortens(count) ||
        Overlay.maybeOf(context) == null) {
      return target;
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
      child: target,
    );
  }

  // The pill, [grown] of the way from a circle at its start, what is in it
  // showing as much.
  Widget _grown(
    double grown, {
    required Color color,
    required BorderRadius corners,
    required List<Widget> children,
  }) {
    final content = Stack(clipBehavior: Clip.none, children: children);
    final decoration = BoxDecoration(color: color, borderRadius: corners);
    if (grown == 1) return DecoratedBox(decoration: decoration, child: content);
    final height = policy.metrics.height;
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        clipBehavior: Clip.none,
        children: [
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: height + (constraints.maxWidth - height) * grown,
            child: Opacity(
              opacity: grown,
              child: DecoratedBox(decoration: decoration),
            ),
          ),
          Positioned.fill(
            child: Opacity(opacity: grown, child: content),
          ),
        ],
      ),
    );
  }

  // [child] as much there as [run] says.
  Widget _shown(ReactionChipRun run, Widget child) => ScaleTransition(
    scale: progress.drive(
      Tween(
        begin: _smallest + (1 - _smallest) * run.from,
        end: _smallest + (1 - _smallest) * run.to,
      ),
    ),
    child: FadeTransition(
      opacity: progress.drive(Tween(begin: run.from, end: run.to)),
      child: child,
    ),
  );

  Rect _pictureIn(ReactionChipBox box) =>
      switch (ReactionPicture.contentOf(chip.reaction, row.set)) {
        // A glyph has no margin of its own.
        ContentKey$Unicode() => box.box,
        _ => box.picture,
      };

  Widget _picture(ReactionChipBox box) {
    final reaction = chip.reaction;
    final rect = _pictureIn(box);
    final picture = ReactionPicture(
      reaction: reaction,
      set: row.set,
      extent: rect.width,
      animate: true,
    );
    return PositionedDirectional(
      start: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: switch (reaction) {
        Reaction$Custom() => ClipRRect(
          borderRadius: BorderRadius.circular(policy.metrics.customCorner),
          child: picture,
        ),
        Reaction$Emoji() => picture,
      },
    );
  }

  Widget? _count(Color ink) {
    final height = policy.metrics.height;
    final style = countStyle.copyWith(color: ink);
    return switch ((policy, chip.box.count)) {
      // Kept with no count, so one that becomes pictures scales out.
      (ReactionChipPolicy$Mobile(), final slot) => PositionedDirectional(
        start: chip.countStart - _countMargin,
        top: 0,
        height: height,
        child: ChromeCounterBadge(
          count: slot == null ? 0 : chip.form.count,
          format: policy.countText,
          fill: const Color(0x00000000),
          textStyle: style,
          height: height,
          padding: _countMargin,
          minTextWidth: policy.metrics.minCountSlot,
          motion: ChromeCounterMotion.reactionChip,
          anchor: ChromeCounterAnchor.start,
        ),
      ),
      (ReactionChipPolicy$Desktop(), final slot?) => PositionedDirectional(
        start: slot.left,
        top: slot.top,
        width: slot.width,
        height: slot.height,
        child: Center(
          child: Text(
            policy.countText(chip.form.count),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            textDirection: TextDirection.ltr,
            textScaler: TextScaler.noScaling,
            style: style,
          ),
        ),
      ),
      (ReactionChipPolicy$Desktop(), null) => null,
    };
  }

  Widget _person(BuildContext context, int index) {
    final ReactionPersonChange(:person, :start, :shown) = chip.people[index];
    final metrics = policy.metrics;
    final size = metrics.personSize;
    final ring = metrics.personRing;
    final picture = ClipOval(child: row.personBuilder(context, person, size));
    final step = switch (Directionality.of(context)) {
      TextDirection.ltr => -metrics.personStep,
      TextDirection.rtl => metrics.personStep,
    };
    return PositionedDirectional(
      key: ValueKey(person),
      start: start.at(progress.value),
      top: (metrics.height - size) / 2,
      width: size,
      height: size,
      child: _shown(
        shown,
        index == 0 || ring == 0
            ? picture
            : ClipPath(
                clipper: _RingClipper(
                  // The picture over this one, in this one's coordinates.
                  over: (Offset(step, 0) & Size.square(size)).inflate(ring),
                ),
                child: picture,
              ),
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
