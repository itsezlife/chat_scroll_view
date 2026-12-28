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
    final place = _isGlyph ? chip.box.box : chip.box.picture;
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
              ChromeCues.play(ChromeMoment.reactionHeld);
              hold();
            },
            null => null,
          },
          onSecondaryTap: hold,
          child: AnimatedBuilder(
            animation: Listenable.merge([progress, _target]),
            builder: (context, child) {
              final landing = _target?.value ?? ReactionLanding.none;
              final waits = landing.flying && _isNew;
              final follows = policy.followsFlight;
              final frame = ReactionChipFrame.of(
                chip,
                progress: progress.value,
                metrics: policy.metrics,
                glyph: _isGlyph,
                grown: waits && follows ? landing.progress : 1,
              );
              final chosen = follows && landing.flying && !_isNew
                  ? 0.0
                  : frame.chosen;
              final ink = Color.lerp(colors.text, colors.chosenText, chosen)!;
              return ChromeInk(
                color: ink.withValues(alpha: alpha),
                borderRadius: corners,
                scale: switch (policy) {
                  ReactionChipPolicy$Mobile() => _press,
                  ReactionChipPolicy$Desktop() => null,
                },
                onTap: press,
                child: ReactionChipBody(
                  frame: frame,
                  color: Color.lerp(colors.fill, colors.chosenFill, chosen)!,
                  textDirection: Directionality.of(context),
                  countMargin: switch (policy) {
                    ReactionChipPolicy$Mobile() => _countMargin,
                    ReactionChipPolicy$Desktop() => 0,
                  },
                  picture: waits ? null : _picture(frame.picture.width),
                  count: _count(ink),
                  people: [
                    for (final ReactionPersonFrame(:person) in frame.people)
                      ClipOval(
                        key: ValueKey(person),
                        child: row.personBuilder(
                          context,
                          person,
                          policy.metrics.personSize,
                        ),
                      ),
                  ],
                ),
              );
            },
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

  // Its picture is drawn as text, without content.
  bool get _isGlyph =>
      switch (ReactionPicture.contentOf(chip.reaction, row.set)) {
        ContentKey$Unicode() => true,
        _ => false,
      };

  Widget _picture(double extent) {
    final reaction = chip.reaction;
    final picture = ReactionActivatedPicture(
      key: _pictureKey,
      reaction: reaction,
      set: row.set,
      extent: extent,
      motion: ReactionStyleScope.of(context).activationOf(policy),
      target: _target,
    );
    return switch (reaction) {
      Reaction$Custom() => ClipRRect(
        key: _pictureKey,
        borderRadius: BorderRadius.circular(policy.metrics.customCorner),
        child: picture,
      ),
      Reaction$Emoji() => picture,
    };
  }

  static const Key _pictureKey = ValueKey('picture');
  static const Key _countKey = ValueKey('count');

  Widget? _count(Color ink) {
    final style = countStyle.copyWith(color: ink);
    return switch ((policy, chip.box.count)) {
      // Kept with no count, so one that becomes pictures scales out.
      (ReactionChipPolicy$Mobile(), final slot) => ChromeCounterBadge(
        key: _countKey,
        count: slot == null ? 0 : chip.form.count,
        format: policy.countText,
        fill: const Color(0x00000000),
        textStyle: style,
        height: policy.metrics.height,
        padding: _countMargin,
        minTextWidth: policy.metrics.minCountSlot,
        motion: ChromeCounterMotion.reactionChip,
        anchor: ChromeCounterAnchor.start,
      ),
      (ReactionChipPolicy$Desktop(), final slot?) => SizedBox(
        key: _countKey,
        width: slot.width,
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
}
