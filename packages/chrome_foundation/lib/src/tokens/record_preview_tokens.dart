import 'dart:ui' show Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:meta/meta.dart';

/// Colours of the row a recorded voice message waits in to be sent: its
/// waveform with the two handles, the time on it, and the button that lets it
/// be heard only once.
///
/// Derived from a [ChromePalette] by [RecordPreviewTokens.fromPalette]; a part
/// of `RecordTokens`.
@immutable
final class RecordPreviewTokens {
  /// A token group with every colour given.
  const RecordPreviewTokens({
    required this.track,
    required this.bar,
    required this.barPlayed,
    required this.barCut,
    required this.handle,
    required this.grip,
    required this.chip,
    required this.onChip,
    required this.bubble,
    required this.bubbleRim,
    required this.onBubble,
    required this.once,
    required this.onOnce,
  });

  /// The group derived from [palette].
  factory RecordPreviewTokens.fromPalette(ChromePalette palette) {
    const white = Color(0xFFFFFFFF);
    final track = palette.accent;
    // One step deeper than the track, so that white on it is read.
    double deeper(double channel, int by) => (channel - by / 255).clamp(0, 1);
    final handle = Color.from(
      alpha: track.a,
      red: deeper(track.r, 17),
      green: deeper(track.g, 18),
      blue: deeper(track.b, 18),
    );
    return RecordPreviewTokens(
      track: track,
      bar: Color.lerp(track, white, 0.46)!,
      barPlayed: white,
      barCut: track,
      handle: handle,
      grip: const Color(0xCCFFFFFF),
      chip: handle,
      onChip: white,
      bubble: const Color(0x99000000),
      bubbleRim: const Color(0x29FFFFFF),
      onBubble: white,
      once: palette.accent,
      onOnce: palette.onAccent,
    );
  }

  /// The kept part of the recording.
  final Color track;

  /// A bar of the waveform.
  final Color bar;

  /// A bar that was heard already, while the take plays.
  final Color barPlayed;

  /// A bar outside the kept part, and the grains it falls into.
  final Color barCut;

  /// The two handles of the kept part.
  final Color handle;

  /// The line in the middle of a handle.
  final Color grip;

  /// Behind the time in the middle of the kept part.
  final Color chip;

  /// The time and the play glyph on [chip].
  final Color onChip;

  /// Behind the times over a handle that is dragged.
  final Color bubble;

  /// The hairline around [bubble].
  final Color bubbleRim;

  /// The times in [bubble].
  final Color onBubble;

  /// The button that lets the recording be heard once, while it is on.
  final Color once;

  /// Its glyph then.
  final Color onOnce;

  /// A copy with the named fields replaced.
  RecordPreviewTokens copyWith({
    Color? track,
    Color? bar,
    Color? barPlayed,
    Color? barCut,
    Color? handle,
    Color? grip,
    Color? chip,
    Color? onChip,
    Color? bubble,
    Color? bubbleRim,
    Color? onBubble,
    Color? once,
    Color? onOnce,
  }) => RecordPreviewTokens(
    track: track ?? this.track,
    bar: bar ?? this.bar,
    barPlayed: barPlayed ?? this.barPlayed,
    barCut: barCut ?? this.barCut,
    handle: handle ?? this.handle,
    grip: grip ?? this.grip,
    chip: chip ?? this.chip,
    onChip: onChip ?? this.onChip,
    bubble: bubble ?? this.bubble,
    bubbleRim: bubbleRim ?? this.bubbleRim,
    onBubble: onBubble ?? this.onBubble,
    once: once ?? this.once,
    onOnce: onOnce ?? this.onOnce,
  );

  List<Color> get _colors => [
    track,
    bar,
    barPlayed,
    barCut,
    handle,
    grip,
    chip,
    onChip,
    bubble,
    bubbleRim,
    onBubble,
    once,
    onOnce,
  ];

  /// Interpolates every field between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static RecordPreviewTokens lerp(
    RecordPreviewTokens a,
    RecordPreviewTokens b,
    double t,
  ) => RecordPreviewTokens(
    track: Color.lerp(a.track, b.track, t)!,
    bar: Color.lerp(a.bar, b.bar, t)!,
    barPlayed: Color.lerp(a.barPlayed, b.barPlayed, t)!,
    barCut: Color.lerp(a.barCut, b.barCut, t)!,
    handle: Color.lerp(a.handle, b.handle, t)!,
    grip: Color.lerp(a.grip, b.grip, t)!,
    chip: Color.lerp(a.chip, b.chip, t)!,
    onChip: Color.lerp(a.onChip, b.onChip, t)!,
    bubble: Color.lerp(a.bubble, b.bubble, t)!,
    bubbleRim: Color.lerp(a.bubbleRim, b.bubbleRim, t)!,
    onBubble: Color.lerp(a.onBubble, b.onBubble, t)!,
    once: Color.lerp(a.once, b.once, t)!,
    onOnce: Color.lerp(a.onOnce, b.onOnce, t)!,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! RecordPreviewTokens) return false;
    final mine = _colors;
    final others = other._colors;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != others[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_colors);

  @override
  String toString() => 'RecordPreviewTokens(track: $track)';
}
