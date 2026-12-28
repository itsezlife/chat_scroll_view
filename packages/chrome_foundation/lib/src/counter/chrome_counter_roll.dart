import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/src/motion/chrome_counter_motion.dart';
import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/foundation.dart';

/// What a [ChromeCounterRoll] does.
enum ChromeCounterPhase {
  /// Nothing moves: the counter shows its text, or nothing.
  rest,

  /// The counter shows: its pill scales in.
  appear,

  /// The counter goes: its pill scales out.
  disappear,

  /// One number changes to another: the changed digits roll, the pill's
  /// width follows.
  replace,
}

/// One text of a [ChromeCounterFrame]: [text] drawn [dy] from its rest
/// (down positive) at [alpha], only the characters [shown] marks. Every
/// layer of a frame is laid out alone and centred in the frame's slot, so a
/// layer whose hidden characters keep their room lines up with the others.
@immutable
final class ChromeCounterLayer {
  /// [text] at [dy] and [alpha]; [shown] null shows every character.
  const ChromeCounterLayer(
    this.text, {
    this.shown,
    this.dy = 0,
    this.alpha = 1,
  });

  /// The characters, each keeping its room even when hidden.
  final String text;

  /// Which characters show, one flag per character; null for all.
  final List<bool>? shown;

  /// How far the layer is from its rest, down positive.
  final double dy;

  /// Its opacity, 0 to 1.
  final double alpha;

  /// Whether the character at [index] shows.
  bool shows(int index) => shown?[index] ?? true;

  @override
  bool operator ==(Object other) =>
      other is ChromeCounterLayer &&
      other.text == text &&
      listEquals(other.shown, shown) &&
      (other.dy - dy).abs() < 1e-9 &&
      (other.alpha - alpha).abs() < 1e-9;

  @override
  int get hashCode =>
      Object.hash(text, Object.hashAll(shown ?? const <bool>[]), dy);

  @override
  String toString() => 'Layer($text, $shown, $dy, $alpha)';
}

/// A counter as it is drawn at one moment: whether a pill shows, the width
/// of its text [slot] (the pill is the slot and its padding), its [scale]
/// about its centre, and the texts in it.
@immutable
final class ChromeCounterFrame {
  /// A frame of the given parts.
  const ChromeCounterFrame({
    required this.visible,
    required this.slot,
    required this.scale,
    required this.layers,
  });

  /// No pill.
  static const ChromeCounterFrame none = ChromeCounterFrame(
    visible: false,
    slot: 0,
    scale: 0,
    layers: [],
  );

  /// Whether a pill is drawn.
  final bool visible;

  /// The text slot's width, lerped while a replace runs.
  final double slot;

  /// The pill's scale about its centre; past 1 in an overshoot or a bump.
  final double scale;

  /// The texts, drawn in order.
  final List<ChromeCounterLayer> layers;

  @override
  bool operator ==(Object other) =>
      other is ChromeCounterFrame &&
      other.visible == visible &&
      (other.slot - slot).abs() < 1e-9 &&
      (other.scale - scale).abs() < 1e-9 &&
      listEquals(other.layers, layers);

  @override
  int get hashCode => Object.hash(visible, slot, scale, Object.hashAll(layers));

  @override
  String toString() => 'Frame($visible, $slot, $scale, $layers)';
}

/// A **counter roll**, headless: how a counter changes from [from] to
/// [to], frame by frame, under a [ChromeCounterMotion].
///
/// A counter's text is its digits, an empty string for a dot (a pill with
/// no number), or null for no counter ([textOf]).
///
/// | From → to | Phase | Drawn |
/// | --- | --- | --- |
/// | the same | rest | [to] still |
/// | none → any | appear | [to]'s pill scales in by the appear curve |
/// | any → none | disappear | [from]'s pill scales out |
/// | a dot → a number, a number → a dot | appear | [to]'s pill scales in |
/// | a change past [ChromeCounterMotion.skipBeyond] | rest | [to] at once |
/// | a number → another | replace | below |
///
/// A replace: with `h` the change's progress
/// ([ChromeCounterMotion.changeOf]), the slot's width lerps from [from]'s
/// to [to]'s by `h`. With as many digits on both sides, a digit that is
/// the same at its place stays still; a changed one rolls: the new one in
/// from [ChromeCounterMotion.travel] away showing by `h`, the old one out
/// as far the other way fading by `h`. With a different count of digits the
/// whole number rolls. A rise (or every change, [ChromeCounterMotion.upOnly])
/// brings the new digits from below and sends the old ones up; a fall the
/// other way. The pill bumps at the middle ([ChromeCounterMotion.bumpAt]).
///
/// Texts that are not plain digits (a count shortened to `1.2K`) come with
/// the number's change, which says a rise from a fall and how far it is.
@immutable
final class ChromeCounterRoll {
  /// The roll from [from] to [to] under [motion]; [change] is by how much
  /// the number changed, read from the texts when null.
  factory ChromeCounterRoll(
    String? from,
    String? to, {
    ChromeCounterMotion motion = ChromeCounterMotion.dialogRow,
    int? change,
  }) {
    final delta =
        change ??
        (int.tryParse(to ?? '') ?? 0) - (int.tryParse(from ?? '') ?? 0);
    final phase = switch ((from, to)) {
      _ when from == to => ChromeCounterPhase.rest,
      (_, null) => ChromeCounterPhase.disappear,
      (null, _) || ('', _) || (_, '') => ChromeCounterPhase.appear,
      _ when _skips(delta, motion) => ChromeCounterPhase.rest,
      _ => ChromeCounterPhase.replace,
    };
    final rise = switch ((from, to)) {
      _ when motion.upOnly => true,
      (_?, _?) => delta > 0,
      _ => true,
    };
    return ChromeCounterRoll._(
      from: phase == ChromeCounterPhase.rest ? to : from,
      to: to,
      phase: phase,
      rise: rise,
      motion: motion,
    );
  }

  /// A counter showing [text] still.
  const ChromeCounterRoll.rest(
    String? text, {
    ChromeCounterMotion motion = ChromeCounterMotion.dialogRow,
  }) : this._(
         from: text,
         to: text,
         phase: ChromeCounterPhase.rest,
         rise: true,
         motion: motion,
       );

  const ChromeCounterRoll._({
    required this.from,
    required this.to,
    required this.phase,
    required this.rise,
    required this.motion,
  });

  /// A counter's text: [count]'s digits while above 0, else an empty string
  /// for a [dot], else null for none.
  static String? textOf(int count, {bool dot = false}) => switch (count) {
    > 0 => '$count',
    _ when dot => '',
    _ => null,
  };

  static bool _skips(int delta, ChromeCounterMotion motion) =>
      switch (motion.skipBeyond) {
        final limit? => delta.abs() > limit,
        null => false,
      };

  /// The text the roll leaves.
  final String? from;

  /// The text the roll ends on.
  final String? to;

  /// What the roll does.
  final ChromeCounterPhase phase;

  /// Whether the new digits come from below.
  final bool rise;

  /// The motion it plays.
  final ChromeCounterMotion motion;

  /// The timing of [phase]; null at rest.
  MotionSpec? get spec => switch (phase) {
    ChromeCounterPhase.rest => null,
    ChromeCounterPhase.appear => motion.appear,
    ChromeCounterPhase.disappear => motion.disappear,
    ChromeCounterPhase.replace => motion.replace,
  };

  /// The text the counter takes room for: [from] while it goes, else [to].
  String? get boxText => phase == ChromeCounterPhase.disappear ? from : to;

  /// The frame at [time], 0 to 1 along the phase's duration (the phase's
  /// curve is applied here), each text's slot measured by [slotOf].
  ChromeCounterFrame frameAt(
    double time, {
    required double Function(String text) slotOf,
  }) {
    final t = time.clamp(0.0, 1.0);
    switch (phase) {
      case ChromeCounterPhase.rest:
        return switch (to) {
          final text? => ChromeCounterFrame(
            visible: true,
            slot: slotOf(text),
            scale: 1,
            layers: [if (text.isNotEmpty) ChromeCounterLayer(text)],
          ),
          null => ChromeCounterFrame.none,
        };
      case ChromeCounterPhase.appear:
        final text = to!;
        return ChromeCounterFrame(
          visible: true,
          slot: slotOf(text),
          scale: motion.appear.curve.transform(t),
          layers: [if (text.isNotEmpty) ChromeCounterLayer(text)],
        );
      case ChromeCounterPhase.disappear:
        final text = from!;
        return ChromeCounterFrame(
          visible: true,
          slot: slotOf(text),
          scale: 1 - motion.disappear.curve.transform(t),
          layers: [if (text.isNotEmpty) ChromeCounterLayer(text)],
        );
      case ChromeCounterPhase.replace:
        final old = from!;
        final now = to!;
        final p = motion.replace.curve.transform(t);
        final h = motion.changeOf(p);
        final travel = rise ? motion.travel : -motion.travel;
        final inDy = travel * (1 - h);
        final outDy = -travel * h;
        final List<ChromeCounterLayer> layers;
        if (old.length == now.length) {
          final same = [for (var i = 0; i < now.length; i++) old[i] == now[i]];
          final changed = [for (final s in same) !s];
          layers = [
            if (same.contains(true)) ChromeCounterLayer(now, shown: same),
            ChromeCounterLayer(now, shown: changed, dy: inDy, alpha: h),
            ChromeCounterLayer(old, shown: changed, dy: outDy, alpha: 1 - h),
          ];
        } else {
          layers = [
            ChromeCounterLayer(now, dy: inDy, alpha: h),
            ChromeCounterLayer(old, dy: outDy, alpha: 1 - h),
          ];
        }
        return ChromeCounterFrame(
          visible: true,
          slot: lerpDouble(slotOf(old), slotOf(now), h)!,
          scale: motion.bumpAt(p, rise: rise),
          layers: layers,
        );
    }
  }

  @override
  String toString() => 'ChromeCounterRoll($from → $to, $phase)';
}
