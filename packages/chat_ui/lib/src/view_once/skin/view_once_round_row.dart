import 'package:flutter/widgets.dart';

/// What a round video's row draws beside its still picture, which its surface
/// takes along: it leaves with all of it, loses it on its way, and has it again
/// as it lands, so that the row can take over unseen.
///
/// `MediaRoundRest` has the media's parts as the row draws them; the pill with
/// the time is the host's.
///
/// ```dart
/// ViewOnceRoundRow(
///   diameter: rest.diameter,
///   veil: rest.veil,
///   control: rest.control,
///   time: const TimePill(),
///   timePlace: pillRect.shift(-circle.topLeft),
/// );
/// ```
@immutable
final class ViewOnceRoundRow {
  /// A circle [diameter] wide with the given parts; one left null is not
  /// drawn.
  const ViewOnceRoundRow({
    required this.diameter,
    this.veil,
    this.control,
    this.time,
    this.timePlace,
  }) : assert(
         (time == null) == (timePlace == null),
         'A pill stands somewhere.',
       );

  /// How wide the circle is in the row.
  final double diameter;

  /// The cover over the picture, laid out [diameter] wide; it grows with the
  /// circle.
  final Widget? veil;

  /// What stands in the circle's middle, as large as in the row all the way.
  final Widget? control;

  /// When the message was sent, in the pill of its row.
  final Widget? time;

  /// Where that is, from the circle's top left corner.
  final Rect? timePlace;
}
