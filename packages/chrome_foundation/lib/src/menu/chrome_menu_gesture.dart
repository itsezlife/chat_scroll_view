import 'package:meta/meta.dart';

/// The gesture and dismissal policy of a **chrome menu**, whatever its look:
/// one pure step from a phase and an event to the next phase and the effect
/// the menu plays. The overlay that shows the menu, a host's own skin and a
/// test all read the same table.
///
/// | phase | event | next | effect |
/// |---|---|---|---|
/// | closed | open (tap or held press) | open (held when by a press) | show |
/// | open, closing | open | unchanged | none: a burst opens one menu |
/// | open, held | slide onto an action, page or back row | marked | mark |
/// | open, held | slide onto anything else | none marked | unmark |
/// | open, held, action marked | lift | closing | choose it |
/// | open, held, page marked | lift | a page deeper | open the page |
/// | open, held, back marked | lift | a page up | close the page |
/// | open, held, none marked, pins | lift | open | none: the menu stays |
/// | open, held, none marked, does not pin | lift | closing | close |
/// | open, held | cancel | open | unmark |
/// | open | tap an action | closing | choose it |
/// | open | tap a page row / the back row | a page deeper / up | open / close the page |
/// | open | the anchor again (double tap), a press outside, close | closing | close |
/// | open, on a page | back | a page up | close the page |
/// | open, on the root | back | closing | close |
/// | closing | gone | closed | none |
/// | closing | anything else | closing | none: a closing menu takes no input |
///
/// A slide is read only while the press that opened the menu is held: a
/// finger lifted, the rows answer taps.
///
/// Whether a held press lifted past the rows **pins** the menu open is the
/// opener's choice, made at the open ([ChromeMenuEvent.open]'s `pinsOnLift`)
/// and kept by the phase: the glass menu pins (the menu stays for taps), the
/// classic popup does not (the gesture that opened it was the whole visit,
/// and its end closes it).
abstract final class ChromeMenuGesture {
  /// The step from [phase] on [event].
  static ChromeMenuStep step(ChromeMenuPhase phase, ChromeMenuEvent event) =>
      switch ((phase, event)) {
        (
          ChromeMenuPhase$Closed(),
          ChromeMenuEvent$Open(:final byHold, :final pinsOnLift),
        ) =>
          (
            phase: ChromeMenuPhase.open(held: byHold, pinsOnLift: pinsOnLift),
            effect: ChromeMenuEffect.show(byHold: byHold),
          ),
        (ChromeMenuPhase$Closed(), _) => _stay(phase),
        (ChromeMenuPhase$Closing(), ChromeMenuEvent$Gone()) => (
          phase: const ChromeMenuPhase.closed(),
          effect: const ChromeMenuEffect.none(),
        ),
        (ChromeMenuPhase$Closing(), _) => _stay(phase),
        (final ChromeMenuPhase$Open open, _) => _open(open, event),
      };

  static ChromeMenuStep _stay(ChromeMenuPhase phase) =>
      (phase: phase, effect: const ChromeMenuEffect.none());

  static const ChromeMenuStep _close = (
    phase: ChromeMenuPhase.closing(),
    effect: ChromeMenuEffect.close(),
  );

  static ChromeMenuStep _open(
    ChromeMenuPhase$Open open,
    ChromeMenuEvent event,
  ) {
    final depth = open.depth;
    ChromeMenuStep pick(ChromeMenuHit hit) => switch (hit) {
      ChromeMenuHit$Action(:final row) => (
        phase: const ChromeMenuPhase.closing(),
        effect: ChromeMenuEffect.choose(row),
      ),
      ChromeMenuHit$Page(:final row) => (
        phase: ChromeMenuPhase.open(depth: depth + 1),
        effect: ChromeMenuEffect.openPage(row),
      ),
      ChromeMenuHit$Back() => (
        phase: ChromeMenuPhase.open(depth: depth > 0 ? depth - 1 : 0),
        effect: const ChromeMenuEffect.closePage(),
      ),
      ChromeMenuHit$None() => (
        phase: ChromeMenuPhase.open(depth: depth),
        effect: const ChromeMenuEffect.none(),
      ),
    };
    return switch (event) {
      ChromeMenuEvent$Open() || ChromeMenuEvent$Gone() => _stay(open),
      ChromeMenuEvent$Slide(:final hit) when open.held => (
        phase: ChromeMenuPhase.open(
          held: true,
          marked: hit,
          depth: depth,
          pinsOnLift: open.pinsOnLift,
        ),
        effect: ChromeMenuEffect.mark(hit),
      ),
      ChromeMenuEvent$Slide() => _stay(open),
      // Past the rows, the lift pins the menu or ends it, as the opener
      // chose.
      ChromeMenuEvent$Lift()
          when open.held &&
              !open.pinsOnLift &&
              open.marked == const ChromeMenuHit.none() =>
        _close,
      ChromeMenuEvent$Lift() when open.held => pick(open.marked),
      ChromeMenuEvent$Lift() => _stay(open),
      ChromeMenuEvent$Cancel() when open.held => (
        phase: ChromeMenuPhase.open(depth: depth),
        effect: const ChromeMenuEffect.mark(ChromeMenuHit.none()),
      ),
      ChromeMenuEvent$Cancel() => _stay(open),
      ChromeMenuEvent$Tap(:final hit) => switch (hit) {
        ChromeMenuHit$None() => _stay(open),
        _ => pick(hit),
      },
      ChromeMenuEvent$Back() when depth > 0 => pick(const ChromeMenuHit.back()),
      ChromeMenuEvent$Back() ||
      ChromeMenuEvent$AnchorAgain() ||
      ChromeMenuEvent$Outside() ||
      ChromeMenuEvent$Close() => _close,
    };
  }
}

/// One step of [ChromeMenuGesture]: the next phase and the effect to play.
typedef ChromeMenuStep = ({ChromeMenuPhase phase, ChromeMenuEffect effect});

// --- Phase ---------------------------------------------------------------------

/// Where a chrome menu is: closed, open, or pouring back.
@immutable
sealed class ChromeMenuPhase {
  const ChromeMenuPhase._();

  /// No menu.
  const factory ChromeMenuPhase.closed() = ChromeMenuPhase$Closed;

  /// The menu is up. [held] while the press that opened it is down and
  /// slides over the rows, [marked] the row under that finger, [depth] how
  /// many pages deep the menu shows, [pinsOnLift] whether that press lifted
  /// past the rows leaves the menu open.
  const factory ChromeMenuPhase.open({
    bool held,
    ChromeMenuHit marked,
    int depth,
    bool pinsOnLift,
  }) = ChromeMenuPhase$Open;

  /// The menu is going: it takes no input.
  const factory ChromeMenuPhase.closing() = ChromeMenuPhase$Closing;
}

/// [ChromeMenuPhase.closed].
final class ChromeMenuPhase$Closed extends ChromeMenuPhase {
  /// Closed.
  const ChromeMenuPhase$Closed() : super._();

  @override
  bool operator ==(Object other) => other is ChromeMenuPhase$Closed;

  @override
  int get hashCode => (ChromeMenuPhase$Closed).hashCode;

  @override
  String toString() => 'closed';
}

/// [ChromeMenuPhase.open].
final class ChromeMenuPhase$Open extends ChromeMenuPhase {
  /// Open.
  const ChromeMenuPhase$Open({
    this.held = false,
    this.marked = const ChromeMenuHit.none(),
    this.depth = 0,
    this.pinsOnLift = true,
  }) : super._();

  /// Whether the press that opened the menu is still down.
  final bool held;

  /// Whether that press, lifted with no row marked, leaves the menu open
  /// (pins it) rather than closing it. Read only while [held].
  final bool pinsOnLift;

  /// The row under that press's finger.
  final ChromeMenuHit marked;

  /// How many pages deep the menu shows; 0 is its own rows.
  final int depth;

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuPhase$Open &&
      other.held == held &&
      other.marked == marked &&
      other.depth == depth &&
      other.pinsOnLift == pinsOnLift;

  @override
  int get hashCode => Object.hash(held, marked, depth, pinsOnLift);

  @override
  String toString() =>
      'open(held: $held, marked: $marked, depth: $depth, '
      'pinsOnLift: $pinsOnLift)';
}

/// [ChromeMenuPhase.closing].
final class ChromeMenuPhase$Closing extends ChromeMenuPhase {
  /// Closing.
  const ChromeMenuPhase$Closing() : super._();

  @override
  bool operator ==(Object other) => other is ChromeMenuPhase$Closing;

  @override
  int get hashCode => (ChromeMenuPhase$Closing).hashCode;

  @override
  String toString() => 'closing';
}

// --- Hit -----------------------------------------------------------------------

/// What lies under a press in an open menu, by what choosing it does.
@immutable
sealed class ChromeMenuHit {
  const ChromeMenuHit._();

  /// Nothing that can be chosen: a gap, a subheader, a custom or disabled
  /// row, or past the rows.
  const factory ChromeMenuHit.none() = ChromeMenuHit$None;

  /// The action at [row] of the page shown.
  const factory ChromeMenuHit.action(int row) = ChromeMenuHit$Action;

  /// The page row at [row] of the page shown.
  const factory ChromeMenuHit.page(int row) = ChromeMenuHit$Page;

  /// The back row of the page shown.
  const factory ChromeMenuHit.back() = ChromeMenuHit$Back;
}

/// [ChromeMenuHit.none].
final class ChromeMenuHit$None extends ChromeMenuHit {
  /// Nothing.
  const ChromeMenuHit$None() : super._();

  @override
  bool operator ==(Object other) => other is ChromeMenuHit$None;

  @override
  int get hashCode => (ChromeMenuHit$None).hashCode;

  @override
  String toString() => 'none';
}

/// [ChromeMenuHit.action].
final class ChromeMenuHit$Action extends ChromeMenuHit {
  /// The action at [row].
  const ChromeMenuHit$Action(this.row) : super._();

  /// Its index among the page's entries.
  final int row;

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuHit$Action && other.row == row;

  @override
  int get hashCode => Object.hash(ChromeMenuHit$Action, row);

  @override
  String toString() => 'action($row)';
}

/// [ChromeMenuHit.page].
final class ChromeMenuHit$Page extends ChromeMenuHit {
  /// The page row at [row].
  const ChromeMenuHit$Page(this.row) : super._();

  /// Its index among the page's entries.
  final int row;

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuHit$Page && other.row == row;

  @override
  int get hashCode => Object.hash(ChromeMenuHit$Page, row);

  @override
  String toString() => 'page($row)';
}

/// [ChromeMenuHit.back].
final class ChromeMenuHit$Back extends ChromeMenuHit {
  /// The back row.
  const ChromeMenuHit$Back() : super._();

  @override
  bool operator ==(Object other) => other is ChromeMenuHit$Back;

  @override
  int get hashCode => (ChromeMenuHit$Back).hashCode;

  @override
  String toString() => 'back';
}

// --- Event ---------------------------------------------------------------------

/// What happened to a chrome menu.
@immutable
sealed class ChromeMenuEvent {
  const ChromeMenuEvent._();

  /// A request to open: a tap on the control, or a press held on it
  /// ([byHold]), which keeps sliding over the rows; [pinsOnLift] whether that
  /// press lifted past the rows leaves the menu open.
  const factory ChromeMenuEvent.open({bool byHold, bool pinsOnLift}) =
      ChromeMenuEvent$Open;

  /// The held press moved over [hit].
  const factory ChromeMenuEvent.slide(ChromeMenuHit hit) =
      ChromeMenuEvent$Slide;

  /// The held press lifted.
  const factory ChromeMenuEvent.lift() = ChromeMenuEvent$Lift;

  /// The held press was cancelled.
  const factory ChromeMenuEvent.cancel() = ChromeMenuEvent$Cancel;

  /// A tap on [hit].
  const factory ChromeMenuEvent.tap(ChromeMenuHit hit) = ChromeMenuEvent$Tap;

  /// The control was pressed again soon after the open: a double tap.
  const factory ChromeMenuEvent.anchorAgain() = ChromeMenuEvent$AnchorAgain;

  /// A press outside the menu.
  const factory ChromeMenuEvent.outside() = ChromeMenuEvent$Outside;

  /// The system back, or Escape.
  const factory ChromeMenuEvent.back() = ChromeMenuEvent$Back;

  /// A request to close from code (a custom row, the host).
  const factory ChromeMenuEvent.close() = ChromeMenuEvent$Close;

  /// The close has played and the menu is gone.
  const factory ChromeMenuEvent.gone() = ChromeMenuEvent$Gone;
}

/// [ChromeMenuEvent.open].
final class ChromeMenuEvent$Open extends ChromeMenuEvent {
  /// An open.
  const ChromeMenuEvent$Open({this.byHold = false, this.pinsOnLift = true})
    : super._();

  /// Whether a held press opened it.
  final bool byHold;

  /// Whether that press, lifted with no row marked, leaves the menu open.
  final bool pinsOnLift;
}

/// [ChromeMenuEvent.slide].
final class ChromeMenuEvent$Slide extends ChromeMenuEvent {
  /// A slide over [hit].
  const ChromeMenuEvent$Slide(this.hit) : super._();

  /// What the finger is over.
  final ChromeMenuHit hit;
}

/// [ChromeMenuEvent.lift].
final class ChromeMenuEvent$Lift extends ChromeMenuEvent {
  /// A lift.
  const ChromeMenuEvent$Lift() : super._();
}

/// [ChromeMenuEvent.cancel].
final class ChromeMenuEvent$Cancel extends ChromeMenuEvent {
  /// A cancel.
  const ChromeMenuEvent$Cancel() : super._();
}

/// [ChromeMenuEvent.tap].
final class ChromeMenuEvent$Tap extends ChromeMenuEvent {
  /// A tap on [hit].
  const ChromeMenuEvent$Tap(this.hit) : super._();

  /// What was tapped.
  final ChromeMenuHit hit;
}

/// [ChromeMenuEvent.anchorAgain].
final class ChromeMenuEvent$AnchorAgain extends ChromeMenuEvent {
  /// The control again.
  const ChromeMenuEvent$AnchorAgain() : super._();
}

/// [ChromeMenuEvent.outside].
final class ChromeMenuEvent$Outside extends ChromeMenuEvent {
  /// A press outside.
  const ChromeMenuEvent$Outside() : super._();
}

/// [ChromeMenuEvent.back].
final class ChromeMenuEvent$Back extends ChromeMenuEvent {
  /// A back.
  const ChromeMenuEvent$Back() : super._();
}

/// [ChromeMenuEvent.close].
final class ChromeMenuEvent$Close extends ChromeMenuEvent {
  /// A close.
  const ChromeMenuEvent$Close() : super._();
}

/// [ChromeMenuEvent.gone].
final class ChromeMenuEvent$Gone extends ChromeMenuEvent {
  /// Gone.
  const ChromeMenuEvent$Gone() : super._();
}

// --- Effect --------------------------------------------------------------------

/// What a step of [ChromeMenuGesture] asks the menu to play.
@immutable
sealed class ChromeMenuEffect {
  const ChromeMenuEffect._();

  /// Nothing.
  const factory ChromeMenuEffect.none() = ChromeMenuEffect$None;

  /// Show the menu; [byHold] plays the long-press feedback.
  const factory ChromeMenuEffect.show({bool byHold}) = ChromeMenuEffect$Show;

  /// Mark [hit] as under the finger.
  const factory ChromeMenuEffect.mark(ChromeMenuHit hit) =
      ChromeMenuEffect$Mark;

  /// Run the action at [row] and close.
  const factory ChromeMenuEffect.choose(int row) = ChromeMenuEffect$Choose;

  /// Show the page of the row at [row].
  const factory ChromeMenuEffect.openPage(int row) = ChromeMenuEffect$OpenPage;

  /// Go back a page.
  const factory ChromeMenuEffect.closePage() = ChromeMenuEffect$ClosePage;

  /// Close the menu.
  const factory ChromeMenuEffect.close() = ChromeMenuEffect$Close;
}

/// [ChromeMenuEffect.none].
final class ChromeMenuEffect$None extends ChromeMenuEffect {
  /// Nothing.
  const ChromeMenuEffect$None() : super._();

  @override
  bool operator ==(Object other) => other is ChromeMenuEffect$None;

  @override
  int get hashCode => (ChromeMenuEffect$None).hashCode;

  @override
  String toString() => 'none';
}

/// [ChromeMenuEffect.show].
final class ChromeMenuEffect$Show extends ChromeMenuEffect {
  /// Show.
  const ChromeMenuEffect$Show({this.byHold = false}) : super._();

  /// Whether a held press opened it.
  final bool byHold;

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuEffect$Show && other.byHold == byHold;

  @override
  int get hashCode => Object.hash(ChromeMenuEffect$Show, byHold);

  @override
  String toString() => 'show(byHold: $byHold)';
}

/// [ChromeMenuEffect.mark].
final class ChromeMenuEffect$Mark extends ChromeMenuEffect {
  /// Mark [hit].
  const ChromeMenuEffect$Mark(this.hit) : super._();

  /// The row to mark; none unmarks.
  final ChromeMenuHit hit;

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuEffect$Mark && other.hit == hit;

  @override
  int get hashCode => Object.hash(ChromeMenuEffect$Mark, hit);

  @override
  String toString() => 'mark($hit)';
}

/// [ChromeMenuEffect.choose].
final class ChromeMenuEffect$Choose extends ChromeMenuEffect {
  /// Choose [row].
  const ChromeMenuEffect$Choose(this.row) : super._();

  /// The action's index among the page's entries.
  final int row;

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuEffect$Choose && other.row == row;

  @override
  int get hashCode => Object.hash(ChromeMenuEffect$Choose, row);

  @override
  String toString() => 'choose($row)';
}

/// [ChromeMenuEffect.openPage].
final class ChromeMenuEffect$OpenPage extends ChromeMenuEffect {
  /// Open the page of [row].
  const ChromeMenuEffect$OpenPage(this.row) : super._();

  /// The page row's index among the page's entries.
  final int row;

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuEffect$OpenPage && other.row == row;

  @override
  int get hashCode => Object.hash(ChromeMenuEffect$OpenPage, row);

  @override
  String toString() => 'openPage($row)';
}

/// [ChromeMenuEffect.closePage].
final class ChromeMenuEffect$ClosePage extends ChromeMenuEffect {
  /// Back a page.
  const ChromeMenuEffect$ClosePage() : super._();

  @override
  bool operator ==(Object other) => other is ChromeMenuEffect$ClosePage;

  @override
  int get hashCode => (ChromeMenuEffect$ClosePage).hashCode;

  @override
  String toString() => 'closePage';
}

/// [ChromeMenuEffect.close].
final class ChromeMenuEffect$Close extends ChromeMenuEffect {
  /// Close.
  const ChromeMenuEffect$Close() : super._();

  @override
  bool operator ==(Object other) => other is ChromeMenuEffect$Close;

  @override
  int get hashCode => (ChromeMenuEffect$Close).hashCode;

  @override
  String toString() => 'close';
}
