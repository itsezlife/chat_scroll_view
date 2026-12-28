import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_pull.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// One frame of a phone's strip that expands: where everything in it is at a
/// pull, and how large.
///
/// Everything is in the strip's own coordinates at rest: its start and top are
/// 0 however far the pull has it grown, so the slots' line stays where it was
/// and [surface] reaches past it. The strip reads from the left;
/// [mirrored] is the same frame right to left.
///
/// Nothing here paints or keeps time: the strip draws what the frame says, and
/// takes presses there.
@immutable
final class ChatMessageMenuStripFrame {
  const ChatMessageMenuStripFrame._({
    required this.size,
    required this.surface,
    required this.radius,
    required this.slots,
    required this.next,
    required this.nextScale,
    required this.control,
    required this.disc,
    required this.iconShift,
  });

  /// The frame of a strip of [shown] slots and its control at [pull], measured
  /// by [layout]; [hasNext] is whether a reaction is left for the pull to
  /// bring out.
  factory ChatMessageMenuStripFrame.of(
    ChatMessageMenuStripLayout layout, {
    required int shown,
    required double pull,
    bool hasNext = true,
  }) {
    final how = layout.pull ?? const ChatMessageMenuStripPull();
    final size = Size(layout.widthFor(shown + 1), layout.height);
    final grown = how.grownBy(pull);
    final top = layout.padding.top;
    double startOf(int index) =>
        layout.padding.left + index * (layout.slot.width + layout.spacing);
    Rect slotAt(double start) => Offset(start, top) & layout.slot;

    final control = slotAt(startOf(shown));
    final disc = layout.controlDisc ?? 0;
    final last = shown == 0 ? 0.0 : startOf(shown - 1);
    return ChatMessageMenuStripFrame._(
      size: size,
      surface: Rect.fromLTRB(0, -grown, size.width, size.height + grown),
      // The ends grow longer, not rounder.
      radius: size.height / 2,
      slots: [
        for (var i = 0; i < shown; i++)
          slotAt(
            startOf(i) - how.shiftOf(startOf(i), width: size.width, pull: pull),
          ),
      ],
      next: hasNext && pull > 0
          ? slotAt(how.nextStart(last, width: size.width, pull: pull))
          : null,
      nextScale: how.nextScale(pull),
      control: control,
      disc: Rect.fromCenter(
        center: control.center,
        width: disc,
        height: disc + 2 * grown,
      ),
      iconShift: grown,
    );
  }

  /// The strip without a pull: what the menu lays out.
  final Size size;

  /// The strip's surface.
  final Rect surface;

  /// The corners of [surface].
  final double radius;

  /// The shown reactions' slots.
  final List<Rect> slots;

  /// The slot of the reaction the pull brings out, at its full size; null
  /// while there is none to see.
  final Rect? next;

  /// How large the reaction in [next] is, as a part of its own size, about the
  /// slot's centre.
  final double nextScale;

  /// The control's slot.
  final Rect control;

  /// The disc under the control's icon, its ends round.
  final Rect disc;

  /// How far under the middle of [disc] the icon is.
  final double iconShift;

  /// This frame right to left.
  ChatMessageMenuStripFrame get mirrored {
    Rect flip(Rect rect) => Rect.fromLTRB(
      size.width - rect.right,
      rect.top,
      size.width - rect.left,
      rect.bottom,
    );
    return ChatMessageMenuStripFrame._(
      size: size,
      surface: surface,
      radius: radius,
      slots: [for (final slot in slots) flip(slot)],
      next: switch (next) {
        final next? => flip(next),
        null => null,
      },
      nextScale: nextScale,
      control: flip(control),
      disc: flip(disc),
      iconShift: iconShift,
    );
  }
}
