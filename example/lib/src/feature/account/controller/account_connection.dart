import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:mpx/mpx.dart' show NetworkClass;

/// The app's connection status: the device's network and the debug panel's
/// network cut feed the [monitor], and the in-process demo server is a
/// [TransportLink] on it, read from its own answers: it comes back
/// [handshake] after the network does (its probe), and then catches up for
/// [catchUp].
///
/// The demo server answers in the process, so its link and catch-up are
/// acted: a stand-in for a real connection's reconnect and for a source's
/// catch-up after it, for the demo sources, whose history is in the
/// process. A backend chat opens a link of its own on [monitor] while it is
/// open.
///
/// Two debug switches cut the connection in the two ways a device loses
/// it:
///
/// | Switch | The device reports | The server | Status |
/// | --- | --- | --- | --- |
/// | [cut] (network cut) | no network | (not asked) | waiting for network |
/// | [serverSilent] | a network | answers nothing | connecting, probed with backoff |
///
/// [serverSilent] is a network that is up but carries nothing (a captive
/// portal, mobile data run out): the link hears one request go unanswered
/// as it turns on, and every probe fails while it stays on. Turned off,
/// the next probe finds the server, as a real network coming back to life
/// is found: no event tells the app, only the probe.
///
/// A real catch-up ([addCatchUp], the message cache's against the backend)
/// runs at each reconnect beside the acted one, and once at launch when
/// the network is up; the status reads Updating while any runs.
///
/// At launch the link is up when the network is, with no acted catch-up:
/// the demo's history is already in the process.
///
/// With account sync on the demo server ([actsCatchUp] false) the acted
/// catch-up is gone: the sync engine's own differences show Updating, and
/// the link coming back ([serverReachable]) is its live feed's
/// resubscribe.
final class AccountConnection {
  /// Follows [network], offline whatever it says while [cut] is on, the
  /// server unanswering while [serverSilent] is on, and shows the status
  /// through [grace].
  AccountConnection({
    required foundation.ValueListenable<NetworkClass> network,
    required ConnectionGrace grace,
    foundation.ValueListenable<bool>? cut,
    foundation.ValueListenable<bool>? serverSilent,
    this.handshake = const Duration(milliseconds: 700),
    this.catchUp = const Duration(milliseconds: 900),
    this.actsCatchUp = true,
    this.probePolicy = LinkProbePolicy.standard,
  }) : _network = network,
       _cut = cut,
       _serverSilent = serverSilent {
    final online = _onlineNow();
    _$online = online;
    monitor = ConnectionMonitor(network: online);
    _$server = TransportLink(
      monitor,
      reachable: online && !_silent,
      policy: probePolicy,
      probe: _probeServer,
    );
    shown = ShownConnectionStatus(monitor, grace: grace);
    network.addListener(_follow);
    cut?.addListener(_follow);
    serverSilent?.addListener(_followSilence);
  }

  final foundation.ValueListenable<NetworkClass> _network;
  final foundation.ValueListenable<bool>? _cut;
  final foundation.ValueListenable<bool>? _serverSilent;

  /// How long the demo server's link takes to come back: one probe's
  /// round trip.
  final Duration handshake;

  /// How long the acted catch-up after a reconnect runs.
  final Duration catchUp;

  /// Whether a reconnect acts a catch-up of [catchUp] (Updating) for the
  /// demo sources; false where account sync catches up for real.
  final bool actsCatchUp;

  /// When the server's link drops and how often it is probed while down.
  final LinkProbePolicy probePolicy;

  /// The demo server's link on [monitor].
  TransportLink get serverLink => _$server;

  /// Whether the demo server's link is up: down with the network or while
  /// the server answers nothing, up again once a probe answers.
  foundation.ValueListenable<bool> get serverReachable =>
      ValueListenableBridge(_$server);

  /// The status as it is; a backend chat opens its link here.
  late final ConnectionMonitor monitor;

  /// The status through the platform's grace: what a header shows.
  late final ShownConnectionStatus shown;

  /// [shown] as a foundation listenable, for the header's line.
  foundation.ValueListenable<ConnectionStatus> get status =>
      ValueListenableBridge(shown);

  late final TransportLink _$server;
  late bool _$online;
  Timer? _$handshake;
  Completer<bool>? _$probe;
  Timer? _$catchUpTimer;
  ConnectionCatchUp? _$catchUp;
  final List<Future<void> Function()> _$catchUps = [];
  final Set<ConnectionCatchUp> _$running = {};

  bool _onlineNow() =>
      _network.value != NetworkClass.none && !(_cut?.value ?? false);

  bool get _silent => _serverSilent?.value ?? false;

  void _follow() {
    final online = _onlineNow();
    if (online == _$online) return;
    _$online = online;
    _stopReconnect();
    // The link hears the network through the monitor: down while it is
    // gone, probed at once when it is back.
    monitor.networkChanged(online: online);
  }

  void _followSilence() {
    // Turning on stands for the first request that goes unanswered; turning
    // off tells the app nothing, the next probe finds the server.
    if (_silent) _$server.unanswered();
  }

  // The demo server's probe: a round trip of [handshake], answered unless
  // the network went meanwhile or the server is silent. The catch-ups begin
  // before it answers: the link up alone would read online for an instant,
  // and the header would show online between the two.
  Future<bool> _probeServer() {
    final probe = _$probe = Completer<bool>();
    _$handshake = Timer(handshake, () {
      _$handshake = null;
      _$probe = null;
      final answered = _$online && !_silent;
      if (answered) {
        if (actsCatchUp) {
          _endCatchUp();
          _$catchUp = monitor.beginCatchUp();
          _$catchUpTimer = Timer(catchUp, _endCatchUp);
        }
        List.of(_$catchUps).forEach(_run);
      }
      probe.complete(answered);
    });
    return probe.future;
  }

  void _endCatchUp() {
    _$catchUpTimer?.cancel();
    _$catchUpTimer = null;
    _$catchUp?.end();
    _$catchUp = null;
  }

  void _stopReconnect() {
    _$handshake?.cancel();
    _$handshake = null;
    _$probe?.complete(false);
    _$probe = null;
    _endCatchUp();
  }

  /// Runs [catchUp] after every reconnect, and now when the server is up
  /// (the app starting online); the returned function stops that.
  ///
  /// Each run is a catch-up on [monitor] (Updating), begun before the
  /// server's link reports up so the status never reads online between,
  /// and ended when [catchUp] completes or fails (a failure is the
  /// catch-up's own to report).
  foundation.VoidCallback addCatchUp(Future<void> Function() catchUp) {
    _$catchUps.add(catchUp);
    if (_$online && _$server.value) _run(catchUp);
    return () => _$catchUps.remove(catchUp);
  }

  void _run(Future<void> Function() catchUp) {
    final running = monitor.beginCatchUp();
    _$running.add(running);
    unawaited(
      Future.sync(
        catchUp,
      ).then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
        running.end();
        _$running.remove(running);
      }),
    );
  }

  /// Opens a link on [monitor] that is up while [reachable] is true (a
  /// backend chat's live channel, while the chat is open); the returned
  /// function closes it.
  foundation.VoidCallback followLink(
    foundation.ValueListenable<bool> reachable,
  ) {
    final link = monitor.openLink(reachable: reachable.value);
    void follow() => link.reachable = reachable.value;
    reachable.addListener(follow);
    return () {
      reachable.removeListener(follow);
      link.close();
    };
  }

  /// Stops following and releases the status.
  void dispose() {
    _network.removeListener(_follow);
    _cut?.removeListener(_follow);
    _serverSilent?.removeListener(_followSilence);
    _stopReconnect();
    _$server.dispose();
    for (final running in _$running) {
      running.end();
    }
    _$running.clear();
    _$catchUps.clear();
    shown.dispose();
    monitor.dispose();
  }
}
