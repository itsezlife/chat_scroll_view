part of 'reaction_chips.dart';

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
    final picture = ReactionActivatedPicture(
      reaction: reaction,
      set: row.set,
      extent: rect.width,
      motion: ReactionStyleScope.of(context).activation,
      target: _target,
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
