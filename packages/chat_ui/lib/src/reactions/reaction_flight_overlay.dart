import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ReactionChipPerson;
import 'package:chat_ui/src/reactions/reaction_chips.dart'
    show ReactionPersonBuilder;
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chat_ui/src/reactions/reaction_flight.dart';
import 'package:chat_ui/src/reactions/reaction_flight_policy.dart';
import 'package:chat_ui/src/reactions/reaction_people_throw.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chat_ui/src/reactions/reaction_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// Draws a chat's **reaction flight** over everything, the message menu it
/// was chosen in included, around the chat ([child]).
///
/// It puts one entry in the app's top overlay while something runs, moved
/// to the front by each new run, and takes no press. It sets the flight's
/// family and motion from its context (`ReactionFlight.configure`), and
/// drops what runs once the chat is covered by another page.
class ReactionFlightOverlay extends StatefulWidget {
  /// The overlay of [flight] over [child].
  const ReactionFlightOverlay({
    required this.flight,
    required this.child,
    this.personBuilder,
    super.key,
  });

  /// The chat's flight; the host's, which disposes it.
  final ReactionFlight flight;

  /// Draws a person thrown out beside an effect; null throws nobody.
  final ReactionPersonBuilder? personBuilder;

  /// The chat.
  final Widget child;

  @override
  State<ReactionFlightOverlay> createState() => _ReactionFlightOverlayState();
}

class _ReactionFlightOverlayState extends State<ReactionFlightOverlay> {
  OverlayEntry? _entry;
  ReactionFlightRun? _front;

  @override
  void initState() {
    super.initState();
    widget.flight.runs.addListener(_onRuns);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configure();
  }

  @override
  void didUpdateWidget(ReactionFlightOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.flight, widget.flight)) return;
    oldWidget.flight.runs.removeListener(_onRuns);
    _remove();
    widget.flight.runs.addListener(_onRuns);
    _configure();
  }

  @override
  void dispose() {
    widget.flight.runs.removeListener(_onRuns);
    _remove();
    super.dispose();
  }

  void _configure() {
    final flight = widget.flight;
    final policy = ReactionStyleScope.of(
      context,
    ).flightOf(ReactionChipsGeometry.policyOf(context));
    final animates =
        TickerMode.valuesOf(context).enabled &&
        !ChromeMotionScope.of(context).speed.isInstant;
    void configure() => flight.configure(policy: policy, animates: animates);
    if (flight.runs.value.isEmpty) return configure();
    // What it drops tells the chips, which may be building now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(widget.flight, flight)) configure();
    });
  }

  void _onRuns() {
    final front = widget.flight.runs.value.lastOrNull;
    if (front == null) return _remove();
    if (identical(front, _front)) return;
    _front = front;
    // A page opened since the last run is over its entry.
    _entry?.remove();
    _entry?.dispose();
    final scopes = ChromeOverlayScopes.capture(context);
    final content = ContentAssetProvider.maybeOf(context);
    final flight = widget.flight;
    final layer = ChromeTextRoot(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: _FlightLayer(
            flight: flight,
            personBuilder: widget.personBuilder,
          ),
        ),
      ),
    );
    final entry = _entry = OverlayEntry(
      builder: (_) => scopes.wrap(switch (content) {
        final content? => ContentAssetProvider(scope: content, child: layer),
        null => layer,
      }),
    );
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  void _remove() {
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    _front = null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The [reaction]'s picture where it is chosen from (a strip's slot), out of
/// its place while it is on its way to its chip.
class ReactionFlightOrigin extends StatelessWidget {
  /// Leaves [child] out while [flight] has [reaction] on its way.
  const ReactionFlightOrigin({
    required this.flight,
    required this.reaction,
    required this.child,
    super.key,
  });

  /// The chat's flight.
  final ReactionFlight flight;

  /// The reaction [child] pictures.
  final Reaction reaction;

  /// The picture.
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: flight,
    child: child,
    builder: (context, child) =>
        Opacity(opacity: flight.isOut(reaction) ? 0 : 1, child: child),
  );
}

class _FlightLayer extends StatelessWidget {
  const _FlightLayer({required this.flight, required this.personBuilder});

  final ReactionFlight flight;
  final ReactionPersonBuilder? personBuilder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: flight.runs,
    builder: (context, runs, _) => Stack(
      fit: StackFit.expand,
      children: [
        for (final run in runs)
          _RunLayer(
            key: ObjectKey(run),
            flight: flight,
            run: run,
            personBuilder: personBuilder,
          ),
      ],
    ),
  );
}

/// One run: its effect's parts, then the picture on its way over them. Each
/// is made once at its largest and placed as it is painted, after the chat's
/// layout, so the run holds to a chip that moves in the same frame.
class _RunLayer extends StatelessWidget {
  const _RunLayer({
    required this.flight,
    required this.run,
    required this.personBuilder,
    super.key,
  });

  final ReactionFlight flight;
  final ReactionFlightRun run;
  final ReactionPersonBuilder? personBuilder;

  @override
  Widget build(BuildContext context) {
    final swarm = run.swarm;
    Widget picture(double extent, {bool animate = false}) => ReactionPicture(
      reaction: run.reaction,
      set: flight.set,
      extent: extent,
      animate: animate,
    );
    return Flow.unwrapped(
      clipBehavior: Clip.none,
      delegate: _RunDelegate(flight: flight, run: run, screen: context),
      children: [
        if (run.content case final content?)
          SizedBox.square(
            dimension: run.policy.effectExtent,
            child: switch (ContentAssetProvider.maybeOf(context)) {
              final scope? => ContentAssetView(
                content: content,
                scope: scope,
                preset: ContentAssetPresets.keyboardCell(
                  extent: run.policy.effectExtent,
                  devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                ),
              ),
              null => null,
            },
          ),
        if (swarm != null)
          for (var i = 0; i < swarm.count; i++)
            RepaintBoundary(child: picture(swarm.largest)),
        if (run.origin case final origin?)
          // A custom emoji plays on its way, as its slot and its chip do.
          RepaintBoundary(child: picture(origin.width, animate: true)),
        if ((personBuilder, run.thrown) case (final build?, final thrown?))
          for (final user in run.people)
            RepaintBoundary(
              child: build(
                context,
                ReactionChipPerson.member(user),
                thrown.largest,
              ),
            ),
      ],
    );
  }
}

class _RunDelegate extends FlowDelegate {
  _RunDelegate({required this.flight, required this.run, required this.screen})
    : super(repaint: flight);

  final ReactionFlight flight;
  final ReactionFlightRun run;
  final BuildContext screen;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      const BoxConstraints();

  @override
  void paintChildren(FlowPaintingContext context) {
    final frame = run.frame;
    if (frame == null) return;
    final ReactionFlightFrame(:opacity) = frame;
    final origin = switch (screen.findRenderObject()) {
      final RenderBox box => box.localToGlobal(Offset.zero),
      _ => Offset.zero,
    };
    final parts = run.swarm?.count ?? 1;
    if (frame.effect case ReactionFlightEffect(:final box, :final elapsed)) {
      final corner = box.topLeft - origin;
      switch (run.swarm) {
        case final swarm?:
          for (var i = 0; i < parts; i++) {
            final copy = swarm.copyAt(i, elapsed);
            if (copy.size <= 0 || copy.opacity <= 0) continue;
            _paint(
              context,
              i,
              center: corner + copy.center,
              scale: copy.size / swarm.largest,
              opacity: copy.opacity * opacity,
              angle: copy.angle,
              mirrored: copy.mirrored,
            );
          }
        case null:
          _paint(
            context,
            0,
            center: box.center - origin,
            scale: 1,
            opacity: opacity,
          );
      }
    }
    if ((frame.effect, run.thrown) case (
      ReactionFlightEffect(:final box, :final elapsed),
      final ReactionPeopleThrow thrown,
    )) {
      final corner = box.topLeft - origin;
      final first = parts + (run.origin == null ? 0 : 1);
      for (var i = 0; first + i < context.childCount; i++) {
        final person = thrown.pictureAt(i, elapsed);
        if (person.size <= 0) continue;
        _paint(
          context,
          first + i,
          center: corner + person.center,
          scale: person.size / thrown.largest,
          opacity: opacity,
          angle: person.angle,
        );
      }
    }
    if (frame.picture case final picture?) {
      _paint(
        context,
        parts,
        center: picture.center - origin,
        scale: picture.width / run.origin!.width,
        opacity: opacity,
      );
    }
  }

  void _paint(
    FlowPaintingContext context,
    int child, {
    required Offset center,
    required double scale,
    required double opacity,
    double angle = 0,
    bool mirrored = false,
  }) {
    final size = context.getChildSize(child)!;
    context.paintChild(
      child,
      opacity: math.min(1, opacity),
      transform: Matrix4.translationValues(center.dx, center.dy, 0)
        ..scaleByDouble(mirrored ? -scale : scale, scale, 1, 1)
        ..rotateZ(angle)
        ..translateByDouble(-size.width / 2, -size.height / 2, 0, 1),
    );
  }

  @override
  bool shouldRepaint(_RunDelegate oldDelegate) =>
      !identical(oldDelegate.run, run) ||
      !identical(oldDelegate.flight, flight);
}
