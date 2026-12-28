import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:flutter/widgets.dart';

/// Builds one part of a view-once surface in place of the package's own,
/// [stock]; [once] is the surface it is on.
typedef ViewOnceSlotBuilder =
    Widget Function(BuildContext context, ViewOnceScope once, Widget stock);

/// The builders a host puts in place of single parts of a view-once surface;
/// the package draws the parts left null. The message's bubble is the host's
/// anyway.
@immutable
final class ViewOnceSlots {
  /// The given builders.
  const ViewOnceSlots({
    this.backdrop,
    this.round,
    this.ring,
    this.waveform,
    this.control,
    this.hint,
    this.close,
  });

  /// What is behind the message, over the whole window.
  final ViewOnceSlotBuilder? backdrop;

  /// The round video, its ring with it.
  final ViewOnceSlotBuilder? round;

  /// The ring around the round video.
  final ViewOnceSlotBuilder? ring;

  /// The draining waveform.
  final ViewOnceSlotBuilder? waveform;

  /// The voice message's control.
  final ViewOnceSlotBuilder? control;

  /// The words that say it plays once.
  final ViewOnceSlotBuilder? hint;

  /// The button that closes the surface.
  final ViewOnceSlotBuilder? close;
}
