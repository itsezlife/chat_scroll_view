import 'package:chat_ui/src/floating/floating_media_controller.dart';
import 'package:chat_ui/src/floating/skin/floating_round_style.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackItem;

/// What the parts of a floating round video are built from.
@immutable
final class FloatingRoundView {
  /// See the fields.
  const FloatingRoundView({
    required this.controller,
    required this.item,
    required this.isOn,
    required this.style,
    required this.clock,
  });

  /// The float.
  final FloatingMediaController controller;

  /// What it shows.
  final PlaybackItem item;

  /// Whether that plays.
  final bool isOn;

  /// Its style.
  final FloatingRoundStyle style;

  /// Tells that time went by: what shows `controller.progress` paints again.
  final Listenable clock;
}

/// Builds a part of a floating round video.
typedef FloatingRoundPartBuilder =
    Widget Function(BuildContext context, FloatingRoundView view);

/// What a host draws in place of the stock parts.
///
/// ```text
/// surface
/// ├── disc       under the picture, with the shadows
/// ├── picture    in its circle; standIn until the player has one
/// └── ring
/// ```
@immutable
final class FloatingRoundParts {
  /// The stock parts, but those given.
  const FloatingRoundParts({
    this.surface,
    this.disc,
    this.picture,
    this.standIn,
    this.ring,
  });

  /// All of it, in the float's circle.
  final FloatingRoundPartBuilder? surface;

  /// What is under the picture.
  final FloatingRoundPartBuilder? disc;

  /// The player's picture.
  final FloatingRoundPartBuilder? picture;

  /// What shows while the player has no picture.
  final FloatingRoundPartBuilder? standIn;

  /// The ring.
  final FloatingRoundPartBuilder? ring;
}
