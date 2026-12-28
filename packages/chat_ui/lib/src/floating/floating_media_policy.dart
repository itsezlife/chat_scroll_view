import 'package:chat_ui/src/floating/floating_media_release.dart';
import 'package:chat_ui/src/floating/floating_media_rest.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// How long a place the user gave a floating picture is kept.
enum FloatingMediaKeep {
  /// As long as the app runs.
  whileRunning,

  /// Over restarts, one place for windows of any size.
  always,

  /// Over restarts, a place for each size of the window.
  perWindowSize,
}

/// When a picture that was thrown out ends its item.
enum FloatingMediaStop {
  /// At once: it falls silent as it is let go.
  atOnce,

  /// Once it is out of the window.
  whenGone,
}

/// The size of a floating picture.
@immutable
final class FloatingMediaSize {
  /// A picture of [extent] with [room] around it.
  const FloatingMediaSize({
    required this.extent,
    this.room = 0,
    this.small,
    this.smallUpTo = 0,
  });

  /// The picture's side.
  final double extent;

  /// The space around it that is still the float's: its shadow, a margin.
  final double room;

  /// Its side in a small window; null for the same.
  final double? small;

  /// The shorter side up to which a window is small.
  final double smallUpTo;

  /// Its side in a [window].
  double extentIn(Size window) =>
      window.shortestSide <= smallUpTo ? small ?? extent : extent;

  /// The whole box in a [window].
  Size boxIn(Size window) => Size.square(extentIn(window) + 2 * room);
}

/// How a platform's floating picture behaves; how it looks and moves is
/// `FloatingMediaStyle`.
///
/// | Value | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | [isOffered] | yes | yes | yes | no |
/// | [size] | 120, 3 around | 150, 120 in a small window | 128, 12 around | — |
/// | [rest] | the sides, any height | the window's corners | the areas' corners | — |
/// | [release] | past a side | by the angle | by the share inside | — |
/// | [keep] | for each window size | while the app runs | always | — |
/// | [stops] | when it is gone | at once | at once | — |
/// | [reveals] | no | no | yes | — |
/// | [waitsForPicture] | no | no | yes | — |
@immutable
final class FloatingMediaPolicy {
  /// A policy of the given values.
  const FloatingMediaPolicy({
    this.isOffered = true,
    this.size = const FloatingMediaSize(extent: 120),
    this.rest = const FloatingMediaSides(),
    this.release = const FloatingMediaRelease$Sides(),
    this.keep = FloatingMediaKeep.whileRunning,
    this.stops = FloatingMediaStop.whenGone,
    this.reveals = false,
    this.waitsForPicture = false,
    this.hidesWhileRecording = true,
  });

  /// The preset of [platform].
  factory FloatingMediaPolicy.of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop => desktop,
    SoundPlatform.web => web,
  };

  /// See the table.
  static const FloatingMediaPolicy android = FloatingMediaPolicy(
    size: FloatingMediaSize(extent: 120, room: 3),
    keep: FloatingMediaKeep.perWindowSize,
  );

  /// See the table.
  static const FloatingMediaPolicy ios = FloatingMediaPolicy(
    size: FloatingMediaSize(extent: 150, small: 120, smallUpTo: 320),
    rest: FloatingMediaCorners(margin: 4, header: 44, composer: 48),
    release: FloatingMediaRelease$Angle(),
    stops: FloatingMediaStop.atOnce,
  );

  /// See the table.
  static const FloatingMediaPolicy desktop = FloatingMediaPolicy(
    size: FloatingMediaSize(extent: 128, room: 12),
    rest: FloatingMediaCorners(usesAreas: true),
    release: FloatingMediaRelease$Inside(),
    keep: FloatingMediaKeep.always,
    stops: FloatingMediaStop.atOnce,
    reveals: true,
    waitsForPicture: true,
  );

  /// See the table.
  static const FloatingMediaPolicy web = FloatingMediaPolicy(isOffered: false);

  /// Whether there is a floating picture at all.
  final bool isOffered;

  /// Its size.
  final FloatingMediaSize size;

  /// Where it may rest.
  final FloatingMediaRest rest;

  /// What letting go of it does.
  final FloatingMediaRelease release;

  /// How long its place is kept.
  final FloatingMediaKeep keep;

  /// When throwing it out ends the item.
  final FloatingMediaStop stops;

  /// Whether a double tap shows the item's message.
  final bool reveals;

  /// Whether it stays hidden until the player has a picture.
  final bool waitsForPicture;

  /// Whether it hides while a round video is recorded; its item plays on.
  final bool hidesWhileRecording;

  /// This policy with some values replaced.
  FloatingMediaPolicy copyWith({
    bool? isOffered,
    FloatingMediaSize? size,
    FloatingMediaRest? rest,
    FloatingMediaRelease? release,
    FloatingMediaKeep? keep,
    FloatingMediaStop? stops,
    bool? reveals,
    bool? waitsForPicture,
    bool? hidesWhileRecording,
  }) => FloatingMediaPolicy(
    isOffered: isOffered ?? this.isOffered,
    size: size ?? this.size,
    rest: rest ?? this.rest,
    release: release ?? this.release,
    keep: keep ?? this.keep,
    stops: stops ?? this.stops,
    reveals: reveals ?? this.reveals,
    waitsForPicture: waitsForPicture ?? this.waitsForPicture,
    hidesWhileRecording: hidesWhileRecording ?? this.hidesWhileRecording,
  );
}
