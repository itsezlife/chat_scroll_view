import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// An item of a mounted message a volume key might start.
@immutable
final class MediaStartCandidate {
  /// [visible] of [id] shows, 0 to 1.
  const MediaStartCandidate({
    required this.id,
    required this.kind,
    required this.visible,
    required this.isOpened,
    this.lifetime = MediaLifetime.none,
    this.isSending = false,
  });

  /// The item.
  final MediaItemId id;

  /// Its kind.
  final MediaItemKind kind;

  /// The share of its picture on screen.
  final double visible;

  /// Whether it was seen before.
  final bool isOpened;

  /// How often it can be seen.
  final MediaLifetime lifetime;

  /// Whether its message is on its way out.
  final bool isSending;
}

/// What else sounds on the device as a volume key goes down.
enum MediaStartFreedom {
  /// Nothing.
  idle,

  /// Another app.
  otherAppPlays,

  /// The app itself: a voice message, a song, a call, a recording.
  busy,
}

/// Which item of a chat the first press of a volume key starts with its
/// sound, where the key would only change the volume of silence.
///
/// | | [android] | [ios] |
/// | --- | --- | --- |
/// | Shows enough | a whole one first, else any that shows | over 70 % of it |
/// | Between two | the upper one | one nobody saw yet, then the upper one |
/// | While another app plays | starts | does not |
///
/// Neither starts one that is seen once, nor one being sent, nor anything
/// while the app itself sounds.
///
/// It is no part of a message's hits: a key has no place on screen. The host
/// hears the key, asks the chat which items show
/// (`MessageMediaState.startCandidates`) and toggles the one chosen.
@immutable
final class MediaVolumeStart {
  /// A start of an item of which more than [over] shows.
  const MediaVolumeStart({
    this.over = 0,
    this.wholeFirst = false,
    this.unopenedFirst = false,
    this.overOtherApps = true,
  });

  /// See the table.
  static const MediaVolumeStart android = MediaVolumeStart(wholeFirst: true);

  /// See the table.
  static const MediaVolumeStart ios = MediaVolumeStart(
    over: .7,
    unopenedFirst: true,
    overOtherApps: false,
  );

  /// More than this share of the item must show.
  final double over;

  /// Whether one that shows whole goes before any other.
  final bool wholeFirst;

  /// Whether one nobody saw yet goes before any other.
  final bool unopenedFirst;

  /// Whether it starts while another app plays.
  final bool overOtherApps;

  /// The item of [candidates], from the top of the screen down, that starts;
  /// null leaves the key to the volume.
  MediaItemId? choose(
    Iterable<MediaStartCandidate> candidates, {
    MediaStartFreedom freedom = MediaStartFreedom.idle,
  }) {
    switch (freedom) {
      case MediaStartFreedom.busy:
        return null;
      case MediaStartFreedom.otherAppPlays when !overOtherApps:
        return null;
      case MediaStartFreedom.otherAppPlays || MediaStartFreedom.idle:
        break;
    }
    final able = [
      for (final it in candidates)
        if ((it.kind == MediaItemKind.round ||
                it.kind == MediaItemKind.video) &&
            it.visible > over &&
            !it.isSending &&
            !it.lifetime.isLimited)
          it,
    ];
    MediaStartCandidate? first(bool Function(MediaStartCandidate) test) =>
        able.where(test).firstOrNull;
    return ((unopenedFirst ? first((it) => !it.isOpened) : null) ??
            (wholeFirst ? first((it) => it.visible >= 1) : null) ??
            able.firstOrNull)
        ?.id;
  }

  @override
  bool operator ==(Object other) =>
      other is MediaVolumeStart &&
      other.over == over &&
      other.wholeFirst == wholeFirst &&
      other.unopenedFirst == unopenedFirst &&
      other.overOtherApps == overOtherApps;

  @override
  int get hashCode =>
      Object.hash(over, wholeFirst, unopenedFirst, overOtherApps);
}
