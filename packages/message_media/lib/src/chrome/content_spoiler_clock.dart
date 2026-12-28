import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// The content scope's clock, as what moves the particles of hidden pictures.
@immutable
final class ContentSpoilerClock implements MediaSpoilerClock {
  const ContentSpoilerClock._(this._clock);

  /// The clock of the content scope over [context].
  ContentSpoilerClock.of(BuildContext context)
    : this._(ContentAssetProvider.of(context).clock);

  final PlaybackClock _clock;

  @override
  Duration get now => _clock.now;

  @override
  VoidCallback follow(
    ValueChanged<Duration> onTick, {
    required Duration frameInterval,
  }) => _clock.follow(onTick, frameInterval: frameInterval).cancel;

  @override
  bool operator ==(Object other) =>
      other is ContentSpoilerClock && identical(other._clock, _clock);

  @override
  int get hashCode => identityHashCode(_clock);
}
