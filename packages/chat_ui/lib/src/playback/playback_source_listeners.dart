import 'package:mpx_player/mpx_player.dart';

/// The listeners of a queue's source: told in the order they came, each once,
/// from a copy, so one may leave as it is told.
abstract base class PlaybackSourceListeners implements PlaybackQueueSource {
  final List<PlaybackSourceListener> _$listeners = [];

  /// Whether a queue hears the source.
  bool get isHeard => _$listeners.isNotEmpty;

  /// The first listener came.
  void onHeard();

  /// The last listener left.
  void onUnheard();

  @override
  void addListener(PlaybackSourceListener listener) {
    if (_$listeners.contains(listener)) return;
    _$listeners.add(listener);
    if (_$listeners.length == 1) onHeard();
  }

  @override
  void removeListener(PlaybackSourceListener listener) {
    if (_$listeners.remove(listener) && _$listeners.isEmpty) onUnheard();
  }

  /// Tells the listeners of [change].
  void tell(PlaybackSourceChange change) {
    for (final listener in [..._$listeners]) {
      if (_$listeners.contains(listener)) listener(change);
    }
  }
}
