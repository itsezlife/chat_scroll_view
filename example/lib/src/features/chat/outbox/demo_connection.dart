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
/// catch-up after it, until the chat catches up for real. A backend chat
/// opens a link of its own on [monitor] while it is open.
///
/// At launch the link is up when the network is, with no catch-up: the
/// demo's history is already in the process.
final class DemoConnection {
  /// Follows [network], offline whatever it says while [cut] is on, and
  /// shows the status through [grace].
  DemoConnection({
    required foundation.ValueListenable<NetworkClass> network,
    required ConnectionGrace grace,
    foundation.ValueListenable<bool>? cut,
    this.handshake = const Duration(milliseconds: 700),
    this.catchUp = const Duration(milliseconds: 900),
  }) : _network = network,
       _cut = cut {
    final online = _onlineNow();
    _$online = online;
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
      return;
    }
    _$handshake = Timer(handshake, () {
      _$handshake = null;
      // The catch-up first: the link up alone would read online for an
      // instant, and the header would show online between the two.
      _$catchUp = monitor.beginCatchUp();
      _$server.reachable = true;
      _$catchUpTimer = Timer(catchUp, _endCatchUp);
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
    shown.dispose();
    monitor.dispose();
  }
}
