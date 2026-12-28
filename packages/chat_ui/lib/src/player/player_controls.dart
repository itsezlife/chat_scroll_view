import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:flutter/foundation.dart';

/// What the parts that the player bar and the full player share work on. Both
/// controllers are one, and tell their listeners when [reading] is another.
abstract interface class PlayerControls implements Listenable {
  /// What it shows, or null while it shows nothing.
  PlayerReading? get reading;

  /// Where the item is now, or where the user holds it; read while painting.
  Duration get position;

  /// Hears that [position] was moved rather than went on: also of an item that
  /// stands, by whoever moved it.
  void addMoveListener(VoidCallback listener);

  /// Stops [listener] from hearing it.
  void removeMoveListener(VoidCallback listener);

  /// The rules of the speed button; null for no button.
  PlayerBarSpeedRule? get speedRule;

  /// The user takes hold of the line.
  void beginSeek();

  /// The held line is at [position].
  void seekTo(Duration position);

  /// The line is let go.
  void endSeek();

  /// The gesture was given up.
  void cancelSeek();

  /// A press on the speed button.
  void tapSpeed();

  /// The speed button is held.
  void holdSpeed();

  /// A pointer rests on the speed button.
  void hoverSpeed();

  /// A step of the speed menu was pressed.
  void pickSpeed(double speed);

  /// The menu's slider was dragged to [speed].
  void slideSpeed(double speed);

  /// The menu's slider was let go.
  void endSpeedSlide();

  /// The speed menu closed.
  void closeSpeedMenu();

  /// Hears what to tell the user.
  void addNoticeListener(ValueChanged<PlayerBarNotice> listener);

  /// Stops [listener] from hearing it.
  void removeNoticeListener(ValueChanged<PlayerBarNotice> listener);

  /// Hears that the speed menu opens.
  void addSpeedMenuListener(VoidCallback listener);

  /// Stops [listener] from hearing it.
  void removeSpeedMenuListener(VoidCallback listener);
}
