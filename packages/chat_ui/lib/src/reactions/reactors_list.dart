import 'dart:math' as math;

import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chat_ui/src/reactions/reactors_controller.dart';
import 'package:chat_ui/src/reactions/reactors_people.dart';
import 'package:chat_ui/src/reactions/reactors_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:control/control.dart';
import 'package:flutter/widgets.dart';

/// One list of who reacted: a row a person, the newest first, the next page
/// asked for while the reader scrolls. As tall as it is given;
/// [heightOf] is its own height.
///
/// While its first page is on the way it shows as many empty rows as there
/// will be. A page that did not load shows as a line that asks for it again.
/// A press on a row is told once ([onOpenUser]); the list opens nothing.
class ReactorsList extends StatefulWidget {
  /// The list of [controller].
  const ReactorsList({
    required this.reactors,
    required this.controller,
    required this.people,
    required this.onOpenUser,
    this.showsReaction = true,
    super.key,
  });

  /// A row's height.
  static const double rowHeight = 50;

  /// The most rows a list shows without scrolling.
  static const int visibleRows = 6;

  /// The height of a list of [count] rows.
  static double heightOf(int count) => rowHeight * count.clamp(1, visibleRows);

  /// Whose list.
  final MessageReactors reactors;

  /// The list.
  final ReactorsController controller;

  /// Names and pictures.
  final ReactorPeople people;

  /// The person of the pressed row is to be opened.
  final ValueChanged<Reactor> onOpenUser;

  /// Whether each row ends with the reaction: not in a list of one.
  final bool showsReaction;

  @override
  State<ReactorsList> createState() => _ReactorsListState();
}

class _ReactorsListState extends State<ReactorsList> {
  var _opened = false;

  void _open(Reactor reactor) {
    if (_opened) return;
    _opened = true;
    widget.onOpenUser(reactor);
  }

  // The page after this one is asked for once the reader is within a page
  // of the end.
  bool _onScroll(ScrollUpdateNotification notification) {
    final controller = widget.controller;
    if (controller.state is ReactorsState$Failed) return false;
    if (notification.metrics.extentAfter <
        ReactorsController.pageOfOne * ReactorsList.rowHeight) {
      controller.load().ignore();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final speed =
        (ChromeMotionScope.maybeOf(context) ?? ChromeMotionData.standard).speed;
    return StateConsumer<ReactorsController, ReactorsState>(
      controller: widget.controller,
      builder: (context, state, _) => AnimatedSwitcher(
        duration: speed.scale(ReactorsTiming.loaded.duration),
        switchInCurve: ReactorsTiming.loaded.curve,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: switch (state) {
          ReactorsState$Failed(:final data) when data.reactors.isEmpty =>
            Center(key: const ValueKey('failed'), child: _retry()),
          ReactorsState(:final data) when data.isUnread => _Waiting(
            key: const ValueKey('waiting'),
            count: math.min(data.expected, ReactorsList.visibleRows),
          ),
          _ => _list(state),
        },
      ),
    );
  }

  Widget _list(ReactorsState state) {
    final ReactorsStateEntity(:reactors, :hasMore) = state.data;
    return NotificationListener<ScrollUpdateNotification>(
      key: const ValueKey('list'),
      onNotification: _onScroll,
      child: ListView.builder(
        primary: false,
        padding: EdgeInsets.zero,
        itemExtent: ReactorsList.rowHeight,
        itemCount: reactors.length + (hasMore ? 1 : 0),
        itemBuilder: (context, index) => switch (index) {
          _ when index < reactors.length => ReactorRow(
            key: ValueKey((reactors[index].user, reactors[index].reaction)),
            reactors: widget.reactors,
            reactor: reactors[index],
            people: widget.people,
            showsReaction: widget.showsReaction,
            onTap: () => _open(reactors[index]),
          ),
          _ when state is ReactorsState$Failed => _retry(),
          _ => const _Waiting(count: 1),
        },
      ),
    );
  }

  Widget _retry() {
    final palette = ChromeThemeScope.paletteOf(context);
    return Semantics(
      button: true,
      child: ChromeInk(
        color: palette.onSurface.withAlpha(0x0F),
        onTap: () => widget.controller.load().ignore(),
        child: SizedBox(
          height: ReactorsList.rowHeight,
          width: double.infinity,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                ChromeStringsScope.reactionOf(context).loadFailed,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: ChromeTypography.of(
                  context,
                ).copyWith(fontSize: 13, color: palette.onSurfaceMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One person who reacted: their picture, their name over when they
/// reacted, and the reaction at the end when [showsReaction].
class ReactorRow extends StatelessWidget {
  /// The row of [reactor].
  const ReactorRow({
    required this.reactors,
    required this.reactor,
    required this.people,
    required this.onTap,
    this.showsReaction = true,
    super.key,
  });

  /// The message's reactors, for whose [reactor] is.
  final MessageReactors reactors;

  /// Who, what and when.
  final Reactor reactor;

  /// Names and pictures.
  final ReactorPeople people;

  /// The row was pressed.
  final VoidCallback onTap;

  /// Whether the row ends with the reaction.
  final bool showsReaction;

  static const double _pictureInset = 10;
  static const double _pictureSize = 34;
  static const double _textInset = 55;
  static const double _endInset = 12;
  static const double _reactionSize = 24;
  static const double _markSize = 16;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final person = reactors.personOf(reactor);
    final name = people.nameOf(person);
    final date = people.dateOf(context, reactor.date);
    return Semantics(
      button: true,
      label: [
        name,
        if (reactor.reaction case Reaction$Emoji(:final emoji)) emoji,
        date,
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: ChromeInk(
        color: palette.onSurface.withAlpha(0x0F),
        onTap: onTap,
        child: SizedBox(
          height: ReactorsList.rowHeight,
          child: Stack(
            children: [
              PositionedDirectional(
                start: _pictureInset,
                top: (ReactorsList.rowHeight - _pictureSize) / 2,
                width: _pictureSize,
                height: _pictureSize,
                child: ClipOval(
                  child: people.personBuilder(context, person, _pictureSize),
                ),
              ),
              PositionedDirectional(
                start: _textInset,
                end: _endInset + (showsReaction ? _reactionSize + 6 : 0),
                top: 0,
                bottom: 0,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: base.copyWith(
                        fontSize: 16,
                        height: 1.2,
                        color: palette.onSurface,
                      ),
                    ),
                    Row(
                      children: [
                        ChromeIcon(
                          ChromeIconId.reaction,
                          size: _markSize,
                          color: palette.onSurfaceMuted,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            date,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: base.copyWith(
                              fontSize: 13,
                              height: 1.2,
                              color: palette.onSurfaceMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (showsReaction)
                PositionedDirectional(
                  end: _endInset,
                  top: (ReactorsList.rowHeight - _reactionSize) / 2,
                  child: ReactionPicture(
                    reaction: reactor.reaction,
                    set: people.set,
                    extent: _reactionSize,
                    animate: true,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rows whose people are on the way.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(double.infinity, ReactorsList.heightOf(count)),
    painter: _WaitingPainter(
      count: count,
      color: ChromeThemeScope.paletteOf(
        context,
      ).onSurface.withValues(alpha: 0.06),
      direction: Directionality.of(context),
    ),
  );
}

class _WaitingPainter extends CustomPainter {
  const _WaitingPainter({
    required this.count,
    required this.color,
    required this.direction,
  });

  final int count;
  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == TextDirection.rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final paint = Paint()..color = color;
    for (var i = 0; i < count; i++) {
      final top = i * ReactorsList.rowHeight;
      canvas
        ..drawCircle(Offset(27, top + 25), 17, paint)
        ..drawRRect(
          RRect.fromLTRBR(
            58,
            top + 21,
            math.max(66, size.width - 53),
            top + 29,
            const Radius.circular(8),
          ),
          paint,
        )
        ..drawCircle(Offset(size.width - 24, top + 25), 12, paint);
    }
  }

  @override
  bool shouldRepaint(_WaitingPainter oldDelegate) =>
      oldDelegate.count != count ||
      oldDelegate.color != color ||
      oldDelegate.direction != direction;
}
