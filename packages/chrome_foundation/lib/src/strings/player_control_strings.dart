/// Strings of a player's controls: what they are called for a screen reader and
/// under a pointer, and the rows of the speed menu.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class PlayerControlStrings {
  /// Control strings with every member given.
  const PlayerControlStrings({
    required this.play,
    required this.pause,
    required this.retry,
    required this.close,
    required this.previous,
    required this.next,
    required this.open,
    required this.position,
    required this.volume,
    required this.mute,
    required this.unmute,
    required this.repeatOff,
    required this.repeatAll,
    required this.repeatOne,
    required this.order,
    required this.reversed,
    required this.shuffled,
    required this.speedSlider,
    required this.speedButton,
    required this.speedStep,
  });

  /// Plays what is paused.
  final String play;

  /// Pauses what plays.
  final String pause;

  /// Tries again what could not play.
  final String retry;

  /// Closes the bar.
  final String close;

  /// To the previous item.
  final String previous;

  /// To the next item.
  final String next;

  /// Opens what plays: its message or the full player.
  final String open;

  /// The line that tells and moves the position.
  final String position;

  /// The volume.
  final String volume;

  /// Mutes the player.
  final String mute;

  /// Lets the player be heard again.
  final String unmute;

  /// The repeat button while nothing repeats.
  final String repeatOff;

  /// It while the queue repeats.
  final String repeatAll;

  /// It while one item repeats.
  final String repeatOne;

  /// The button of the order.
  final String order;

  /// The reversed order.
  final String reversed;

  /// The random order.
  final String shuffled;

  /// The slider of the speed menu.
  final String speedSlider;

  /// The speed button at a speed, given in digits ("1.5").
  final String Function(String speed) speedButton;

  /// A step of the speed menu by its name ("Fast"), or null for one that goes
  /// by its digits alone.
  final String? Function(double speed) speedStep;
}
