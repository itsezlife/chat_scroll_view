import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:mpx/mpx.dart' show NetworkClass;

/// The app's connection status: the device's network and the debug panel's
/// network cut feed the [monitor], and the in-process demo server is a link
/// on it, which comes back [handshake] after the network does and then
/// catches up for [catchUp].
///
/// The demo server answers in the process, so its link and catch-up are
/// acted: a stand-in for a real connection's reconnect and for a source's
/// catch-up after it, for the demo sources, whose history is in the
/// process. A backend chat opens a link of its own on [monitor] while it is
/// open.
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
final class DemoConnection {
  /// Follows [network], offline whatever it says while [cut] is on, and
  /// shows the status through [grace].
  DemoConnection({
    required foundation.ValueListenable<NetworkClass> network,
    required ConnectionGrace grace,
    foundation.ValueListenable<bool>? cut,
    this.handshake = const Duration(milliseconds: 700),
    this.catchUp = const Duration(milliseconds: 900),
    this.actsCatchUp = true,
  }) : _network = network,
       _cut = cut {
    final online = _onlineNow();
    _$online = online;
    _$serverUp.value = online;
    monitor = ConnectionMonitor(network: online);
    _$server = monitor.openLink(reachable: online);
    shown = ShownConnectionStatus(monitor, grace: grace);
    network.addListener(_follow);
    cut?.addListener(_follow);
  }

  final foundation.ValueListenable<NetworkClass> _network;
  final foundation.ValueListenable<bool>? _cut;

  /// How long the demo server's link takes to come back after the network.
  final Duration handshake;

  /// How long the acted catch-up after a reconnect runs.
  final Duration catchUp;

  /// Whether a reconnect acts a catch-up of [catchUp] (Updating) for the
  /// demo sources; false where account sync catches up for real.
  final bool actsCatchUp;

  /// Whether the demo server's link is up: down with the network, up
  /// again [handshake] after it.
  foundation.ValueListenable<bool> get serverReachable => _$serverUp;
  final foundation.ValueNotifier<bool> _$serverUp = foundation.ValueNotifier(
    false,
  );

  /// The status as it is; a backend chat opens its link here.
  late final ConnectionMonitor monitor;

  /// The status through the platform's grace: what a header shows.
  late final ShownConnectionStatus shown;

  /// [shown] as a foundation listenable, for the header's line.
  foundation.ValueListenable<ConnectionStatus> get status =>
      ValueListenableBridge(shown);

  late final ConnectionLink _$server;
  late bool _$online;
  Timer? _$handshake;
  Timer? _$catchUpTimer;
  ConnectionCatchUp? _$catchUp;
  final List<Future<void> Function()> _$catchUps = [];
  final Set<ConnectionCatchUp> _$running = {};

  bool _onlineNow() =>
      _network.value != NetworkClass.none && !(_cut?.value ?? false);

  void _follow() {
    final online = _onlineNow();
    if (online == _$online) return;
    _$online = online;
    monitor.networkChanged(online: online);
    _stopReconnect();
    if (!online) {
      _$server.reachable = false;
      _$serverUp.value = false;
      return;
    }
    _$handshake = Timer(handshake, () {
      _$handshake = null;
      // The catch-up first: the link up alone would read online for an
      // instant, and the header would show online between the two.
      if (actsCatchUp) _$catchUp = monitor.beginCatchUp();
      List.of(_$catchUps).forEach(_run);
      _$server.reachable = true;
      _$serverUp.value = true;
      if (actsCatchUp) _$catchUpTimer = Timer(catchUp, _endCatchUp);
    });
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
    if (_$online && _$server.reachable) _run(catchUp);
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
    _stopReconnect();
    for (final running in _$running) {
      running.end();
    }
    _$running.clear();
    _$catchUps.clear();
    _$serverUp.dispose();
    shown.dispose();
    monitor.dispose();
  }
}
