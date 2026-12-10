import 'package:chrome_foundation/src/motion/chrome_menu_timing.dart';
import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:chrome_foundation/src/motion/overshoot_curve.dart';
import 'package:flutter/animation.dart';
import 'package:meta/meta.dart';

/// The pointer timing of a **peek**: how long a press is held before it
/// opens, when its menu comes up by itself, how long it waits for its
/// content. A motion speed does not stretch these; [PeekMotion] is the
/// motion.
abstract final class PeekTiming {
  /// A press held on a row before its card peek opens: the platform's long
  /// press (400 ms on Android), the chrome menus' hold.
  static const Duration cardHold = ChromeMenuTiming.hold;

  /// A press held on a list's row before its long press fires, whether it
  /// selects the row, lifts it to move or opens its card peek: 500 ms. A
  /// list reads a long press as the platform's tap timeout (100 ms) and
  /// its long press (400 ms) one after the other, so a row's hold is
  /// longer than a lone control's ([cardHold]).
  static const Duration rowHold = Duration(milliseconds: 500);

  /// A finger held on a cell before its content peek opens: 200 ms.
  static const Duration contentHold = Duration(milliseconds: 200);

  /// A mouse button held on a cell before its content peek opens: the drag
  /// time, 500 ms.
  static const Duration contentPointerHold = Duration(milliseconds: 500);

  /// When the menu of a sticker or a custom emoji opens by itself while
  /// it is held: 1300 ms after the peek.
  static const Duration stickerMenu = Duration(milliseconds: 1300);

  /// When a GIF's menu opens by itself while it is held: 2000 ms.
  static const Duration gifMenu = Duration(milliseconds: 2000);

  /// When the menu of a peek opened with its menu comes up: one frame.
  static const Duration instantMenu = Duration(milliseconds: 16);

  /// How long a peek that waits for its content waits before it opens all
  /// the same: 200 ms (the held open's timeout).
  static const Duration readyTimeout = Duration(milliseconds: 200);

  /// The longest press on the content that is a tap (and expands a card
  /// peek): the platform's tap timeout, 100 ms.
  static const Duration tapTimeout = Duration(milliseconds: 100);

  /// How long a press held on a card peek's content takes before the card
  /// claims it, so no long press in the content fires: the platform's long
  /// press, 400 ms, shorter than the content's own (a chat's 500 ms).
  static const Duration cardContentHold = ChromeMenuTiming.hold;

  /// How long a chosen row's work waits after the close starts, for a row
  /// whose effect reorders what the peek stood over (a pin): 100 ms.
  static const Duration reorderDelay = Duration(milliseconds: 100);
}

/// How a **peek** comes up, goes and expands: one progress drives every
/// value of its frame (porting rule 3), eased by [open] while it comes up
/// and by [close] while it goes.
///
/// A value; the presets are the two looks (the card and the
/// content), the second with its mouse variant.
@immutable
final class PeekMotion {
  /// A motion; see the fields.
  const PeekMotion({required this.open, required this.close, this.expand});

  /// The card peek (a screen in a card): up over 190 ms on an overshoot of
  /// tension 1.02, down over 150 ms ease-out-quint; expanding, the card
  /// fills the window and bounces 1 → 1.05 → 1 over 200 ms ease-in-out.
  static const PeekMotion card = PeekMotion(
    open: MotionSpec(Duration(milliseconds: 190), OvershootCurve(1.02)),
    close: MotionSpec(Duration(milliseconds: 150), Curves.easeOutQuint),
    expand: MotionSpec(Duration(milliseconds: 200), Curves.easeInOut),
  );

  /// The content peek (a sticker, a GIF, an emoji): 120 ms linear both
  /// ways.
  static const PeekMotion content = PeekMotion(
    open: MotionSpec(Duration(milliseconds: 120), Curves.linear),
    close: MotionSpec(Duration(milliseconds: 120), Curves.linear),
  );

  /// The content peek a mouse opened: 150 ms linear both ways, a fade with
  /// no scale.
  static const PeekMotion contentPointer = PeekMotion(
    open: MotionSpec(Duration(milliseconds: 150), Curves.linear),
    close: MotionSpec(Duration(milliseconds: 150), Curves.linear),
  );

  /// A pulled peek settling back to rest as its menu comes up: 350 ms on
  /// the ease `cubic-bezier(0.25, 0.1, 0.25, 1)`.
  static const MotionSpec pullSettle = MotionSpec(
    Duration(milliseconds: 350),
    Curves.ease,
  );

  /// The coming up.
  final MotionSpec open;

  /// The going. Its curve is read forward over the going's own time, so
  /// the shown value is `1 - close.curve(elapsed / duration)`.
  final MotionSpec close;

  /// The expand's bounce; null for a peek that does not expand.
  final MotionSpec? expand;

  /// The eased value of a raw progress [raw] (0 hidden, 1 up), going when
  /// [closing]. May pass 1 on an overshooting open.
  double valueOf(double raw, {required bool closing}) =>
      closing ? 1 - close.curve.transform(1 - raw) : open.curve.transform(raw);

  /// The eased value of the expand's raw progress [raw].
  double expandValueOf(double raw) => expand?.curve.transform(raw) ?? raw;

  @override
  bool operator ==(Object other) =>
      other is PeekMotion &&
      other.open == open &&
      other.close == close &&
      other.expand == expand;

  @override
  int get hashCode => Object.hash(open, close, expand);
}
