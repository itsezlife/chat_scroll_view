import 'dart:async';
import 'dart:math' as math;

import 'package:content_model/src/connection/connection_monitor.dart';
import 'package:listen/listen.dart';

/// How a [TransportLink] decides its server is gone and how often it checks
/// for it to come back.
///
/// | | [standard] |
/// | --- | --- |
/// | [unansweredToDrop] | 1 |
/// | [firstProbeDelay] | 1 s |
/// | [maxProbeDelay] | 16 s |
final class LinkProbePolicy {
  /// A policy with these values.
  const LinkProbePolicy({
    this.unansweredToDrop = 1,
    this.firstProbeDelay = const Duration(seconds: 1),
    this.maxProbeDelay = const Duration(seconds: 16),
  }) : assert(unansweredToDrop > 0, 'A link drops on at least one request');

  /// The values the app uses unless it has a reason not to.
  static const LinkProbePolicy standard = LinkProbePolicy();

  /// How many requests in a row going unanswered take the link down.
  ///
  /// One by default: an unanswered request has already waited out its own
  /// timeout, which is the evidence; a second wait would keep a dead link
  /// reading online for another timeout.
  final int unansweredToDrop;

  /// How long after the link went down the first probe runs.
  final Duration firstProbeDelay;

  /// The longest wait between two probes; each failed probe doubles the
  /// wait up to it.
  final Duration maxProbeDelay;

  /// The wait before the probe that follows [failedProbes] failed ones.
  Duration probeDelay(int failedProbes) {
    final doubled =
        firstProbeDelay.inMicroseconds *
        math.pow(2, math.min(failedProbes, 30));
    return Duration(
      microseconds: math.min(doubled, maxProbeDelay.inMicroseconds).toInt(),
    );
  }
}

/// A link of a [ConnectionMonitor] read from its transport's own evidence,
/// not from the device's network: a server the app reaches by requests.
///
/// The device can report a network that carries nothing (a captive portal,
/// mobile data run out, a dead access point). The status must read
/// connecting then, and only the requests can tell: the link's owner
/// reports each request the server [answered] (any answer, an error status
/// included, proves the server is reached) and each that went
/// [unanswered] (a timeout, a socket that failed, a lookup that failed).
///
/// | Evidence | Link |
/// | --- | --- |
/// | a request answered | up; probing stops |
/// | [LinkProbePolicy.unansweredToDrop] requests unanswered in a row | down; probing starts |
/// | a probe answered | up |
/// | a probe unanswered (or thrown) | stays down; the next probe waits twice as long, up to [LinkProbePolicy.maxProbeDelay] |
/// | the device's network goes | down; probing stops (the status waits for the network) |
/// | the device's network comes back | down (its last answer is from before); a probe at once, then the waits from the first |
///
/// While the link is down and the device has a network, [probe] runs, one
/// at a time, after [LinkProbePolicy.probeDelay]: a lightweight request of
/// the owner's that answers true when the server answered. A probe that
/// was running when the network went is not counted.
///
/// [value] is whether the link is up; listeners hear each change. [dispose]
/// takes the link out of the monitor and stops probing. Dispose it before
/// the monitor.
final class TransportLink with ChangeNotifier implements ValueListenable<bool> {
  /// A link on the monitor given, up when [reachable] says so; it probes
  /// at once when it starts down while the device has a network.
  TransportLink(
    this._monitor, {
    required Future<bool> Function() probe,
    this.policy = LinkProbePolicy.standard,
    bool reachable = false,
  }) : _probe = probe,
       _$network = _monitor.network {
    _$link = _monitor.openLink(reachable: reachable);
    _monitor.addListener(_followNetwork);
    if (!reachable) _probeNow();
  }

  final ConnectionMonitor _monitor;
  final Future<bool> Function() _probe;

  /// When to drop and how often to probe.
  final LinkProbePolicy policy;

  late final ConnectionLink _$link;
  bool _$network;
  int _$unanswered = 0;
  int _$failedProbes = 0;
  Timer? _$probeTimer;
  bool _$probing = false;

  /// Counts the network's losses: a probe begun in an earlier one is not
  /// evidence any more.
  int _$networkEpoch = 0;
  bool _$closed = false;

  /// Whether the server is reached.
  @override
  bool get value => _$link.reachable;

  /// Whether a probe is due or running.
  bool get isProbing => _$probeTimer != null || _$probing;

  /// A request reached the server and it answered.
  void answered() {
    if (_$closed) return;
    _$unanswered = 0;
    _$failedProbes = 0;
    _cancelProbe();
    _setReachable(true);
  }

  /// A request got no answer from the server.
  void unanswered() {
    if (_$closed || !_$link.reachable) return;
    _$unanswered++;
    if (_$unanswered < policy.unansweredToDrop) return;
    _$unanswered = 0;
    _setReachable(false);
    _scheduleProbe();
  }

  void _followNetwork() {
    final network = _monitor.network;
    if (_$closed || network == _$network) return;
    _$network = network;
    _$networkEpoch++;
    _$unanswered = 0;
    _$failedProbes = 0;
    _cancelProbe();
    // Lost or back, the last answer predates the change: the link is down
    // until the server answers on the network the device has now.
    _setReachable(false);
    if (network) _probeNow();
  }

  // A probe out of turn (the link starting down, the network back): its
  // failure does not count, so the waits after it start at the first.
  void _probeNow() {
    if (!_$network) return;
    unawaited(_runProbe(counted: false));
  }

  void _scheduleProbe() {
    if (_$closed || !_$network || _$link.reachable || isProbing) return;
    _$probeTimer = Timer(policy.probeDelay(_$failedProbes), () {
      _$probeTimer = null;
      unawaited(_runProbe());
    });
  }

  Future<void> _runProbe({bool counted = true}) async {
    if (_$closed || _$probing) return;
    _$probing = true;
    final epoch = _$networkEpoch;
    bool answered;
    try {
      answered = await _probe();
    } on Object {
      // A probe that throws reached nothing; the owner reports its own
      // failures where it makes them.
      answered = false;
    }
    _$probing = false;
    if (_$closed || _$link.reachable) return;
    if (epoch != _$networkEpoch) {
      // Not evidence of this network; the probe it asked for when it came
      // back found this one running, so it runs now.
      _probeNow();
      return;
    }
    if (answered) {
      this.answered();
      return;
    }
    if (counted) _$failedProbes++;
    _scheduleProbe();
  }

  void _cancelProbe() {
    _$probeTimer?.cancel();
    _$probeTimer = null;
  }

  void _setReachable(bool reachable) {
    if (_$link.reachable == reachable) return;
    _$link.reachable = reachable;
    notifyListeners();
  }

  /// Takes the link out of the monitor and stops probing; silent after.
  /// Idempotent. A probe still running is let finish and not heard.
  @override
  void dispose() {
    if (_$closed) return;
    _$closed = true;
    _cancelProbe();
    _monitor.removeListener(_followNetwork);
    _$link.close();
    super.dispose();
  }
}
