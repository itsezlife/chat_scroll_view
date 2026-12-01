import 'dart:async';

import 'package:content_model/src/connection/connection_status.dart';
import 'package:listen/listen.dart';

/// How long a connection status other than online waits before the user is
/// told it, per platform: a drop shorter than the grace never shows.
///
/// | | [appearDelay] | [startDelay] | [showsUpdating] |
/// | --- | --- | --- | --- |
/// | [mobile] | 0.3 s | none | yes |
/// | [desktop] | 1 s | 3 s | no |
/// | [web] | 0.4 s | 2 s | yes |
///
/// Going back to online, and from one status other than online to another,
/// shows at once on every platform. The host picks the preset of the
/// platform it runs on, or builds its own.
final class ConnectionGrace {
  /// A grace with these delays.
  const ConnectionGrace({
    required this.appearDelay,
    this.startDelay = Duration.zero,
    this.showsUpdating = true,
  });

  /// Android and iOS.
  static const ConnectionGrace mobile = ConnectionGrace(
    appearDelay: Duration(milliseconds: 300),
  );

  /// A desktop window: a connection the app is still making at launch is
  /// not news, and a catch-up is not shown at all.
  static const ConnectionGrace desktop = ConnectionGrace(
    appearDelay: Duration(seconds: 1),
    startDelay: Duration(seconds: 3),
    showsUpdating: false,
  );

  /// A browser, wide or narrow: the first connection gets its own wait.
  static const ConnectionGrace web = ConnectionGrace(
    appearDelay: Duration(milliseconds: 400),
    startDelay: Duration(seconds: 2),
  );

  /// How long a status other than online lasts before it shows; it shows
  /// the status at the end of the wait, which may have changed meanwhile.
  final Duration appearDelay;

  /// How long from the start of the following ([ShownConnectionStatus])
  /// nothing but online shows: a status due earlier shows when it ends.
  final Duration startDelay;

  /// Whether [ConnectionStatus.updating] shows; without it a catch-up reads
  /// as online.
  final bool showsUpdating;
}

/// The [ConnectionStatus] a header shows: [source]'s, through a
/// [ConnectionGrace].
///
/// Starts at [ConnectionStatus.online]. A status other than online shows
/// once it has lasted [ConnectionGrace.appearDelay] and
/// [ConnectionGrace.startDelay] has passed since this was made; online
/// shows at once, as does a change between two statuses other than online
/// while one is shown. Made once for the app beside its monitor, so a
/// header built later reads what is already shown.
///
/// Notifies once per change of [value]. [dispose] stops following [source]
/// (which its owner disposes) and cancels the timers.
final class ShownConnectionStatus
    with ChangeNotifier
    implements ValueListenable<ConnectionStatus> {
  /// Follows [source] through [grace].
  ShownConnectionStatus(this.source, {required this.grace}) {
    if (grace.startDelay > Duration.zero) {
      _$startGate = Timer(grace.startDelay, _openGate);
    }
    source.addListener(_follow);
    _follow();
  }

  /// The status as it is.
  final ValueListenable<ConnectionStatus> source;

  /// The waits before a status shows.
  final ConnectionGrace grace;

  ConnectionStatus _$value = ConnectionStatus.online;

  /// Runs until [ConnectionGrace.startDelay] has passed; null after.
  Timer? _$startGate;

  /// Runs while a status other than online waits for its appear delay.
  Timer? _$appear;

  /// Whether the appear delay ended while the start gate was still shut.
  bool _$due = false;

  bool _$disposed = false;

  @override
  ConnectionStatus get value => _$value;

  /// [source]'s status as this grace may show it.
  ConnectionStatus get _target => switch (source.value) {
    ConnectionStatus.updating when !grace.showsUpdating =>
      ConnectionStatus.online,
    final status => status,
  };

  void _follow() {
    if (_$disposed) return;
    final target = _target;
    if (target.isOnline || !_$value.isOnline) {
      // Back to online, or from one shown status to another: at once.
      _cancelWait();
      _show(target);
      return;
    }
    // Online shown, another status begun: it waits, unless it already does.
    if (_$appear != null || _$due) return;
    _$appear = Timer(grace.appearDelay, _appearDelayEnded);
  }

  void _appearDelayEnded() {
    _$appear = null;
    if (_$startGate != null) {
      _$due = true;
      return;
    }
    _show(_target);
  }

  void _openGate() {
    _$startGate = null;
    if (!_$due) return;
    _$due = false;
    _show(_target);
  }

  void _cancelWait() {
    _$appear?.cancel();
    _$appear = null;
    _$due = false;
  }

  void _show(ConnectionStatus status) {
    if (status == _$value) return;
    _$value = status;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    source.removeListener(_follow);
    _cancelWait();
    _$startGate?.cancel();
    _$startGate = null;
    super.dispose();
  }
}
