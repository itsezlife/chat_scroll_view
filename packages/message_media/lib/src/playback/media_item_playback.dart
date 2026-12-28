import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:message_media/src/playback/media_playback_level.dart';
import 'package:message_media/src/playback/media_playback_state.dart';

/// How rows read and drive the playback of their media items.
///
/// A row is a view of playback and never owns it: it reads its item's state
/// by id and sends the user's intents. The host binds this to its player,
/// one object for the whole app, and puts it above its chats with
/// [MediaItemPlaybackScope]; without one, rows show their items idle and
/// their controls do nothing.
///
/// [stateOf] is a listenable per item, so a position tick reaches only the
/// row that plays. An intent for an item it cannot serve is ignored, or
/// answered in the item's state (`MediaPlaybackState$Idle.refusal`); none
/// throws.
abstract interface class MediaItemPlayback {
  /// How [id] plays; the same listenable while anyone listens to it, and one
  /// that notifies for no other item.
  ValueListenable<MediaPlaybackState> stateOf(MediaItemId id);

  /// The round video a slot has, playing or paused, or null: what plays by
  /// itself in the chats stands still meanwhile, where the policy says so
  /// (`MediaRoundRowPolicy.stills`).
  ValueListenable<MediaItemId?> get playingRound;

  /// Whether pictures are played here at all. Where they are not, a round
  /// video stays the silent loop it is at rest while its sound plays.
  bool get playsPictures;

  /// The moving picture of [id], or null while there is none to show: the
  /// item is not a slot's, its first frame is not here, or nothing on this
  /// platform plays pictures. The picture fills the box it is given, and one
  /// place shows it at a time.
  ValueListenable<WidgetBuilder?> pictureOf(MediaItemId id);

  /// How loud [id] is now, or null while it does not play or the player
  /// tells no level. A row that shows a level reads it as often as its
  /// policy says (`MediaRowLevel.interval`), so it may change with every
  /// buffer.
  ValueListenable<MediaPlaybackLevel?> levelOf(MediaItemId id);

  /// Starts [id], pauses it, or goes on with it.
  ///
  /// A start that is refused says so in the item's state, each time anew: an
  /// earlier refusal is cleared first, so a second tap is told again.
  void toggle(MediaItemId id);

  /// Moves [id] to [fraction] of its length, 0 to 1. For an idle item it
  /// sets where a later start begins.
  void seek(MediaItemId id, double fraction);

  /// The user took hold of [id]'s position. With [pauses] it is silent until
  /// [endScrub]; [seek] says where the hold is.
  void beginScrub(MediaItemId id, {bool pauses = false});

  /// The user let go of [id]'s position. It goes on as before
  /// [beginScrub], or plays whatever it was at when [plays].
  void endScrub(MediaItemId id, {bool plays = false});

  /// Plays [id], and what the host plays at the same speed, at [speed].
  void setSpeed(MediaItemId id, double speed);

  /// Runs [id] at [rate] times its own time while the user holds it so, and
  /// back at the speed it had with null. It is no choice of a speed: the
  /// item's state tells the one the user chose, and the host keeps that one.
  void scan(MediaItemId id, double? rate);

  /// The user asked for the transcript of [id]: the host gets it when it
  /// has none.
  void openTranscript(MediaItemId id);
}

/// Gives the rows below it the host's [playback].
class MediaItemPlaybackScope extends InheritedWidget {
  /// Provides [playback] to [child] and below.
  const MediaItemPlaybackScope({
    required this.playback,
    required super.child,
    super.key,
  });

  /// The host's playback.
  final MediaItemPlayback playback;

  /// The playback of the nearest scope, or null.
  static MediaItemPlayback? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<MediaItemPlaybackScope>()
      ?.playback;

  @override
  bool updateShouldNotify(MediaItemPlaybackScope oldWidget) =>
      playback != oldWidget.playback;
}
