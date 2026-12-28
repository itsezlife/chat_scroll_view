import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;

/// The in-process server's link on the app's connection status.
///
/// The server answers in the process, so what a real connection does is
/// acted: the link comes back [handshake] after the network does (its probe),
/// and then, where nothing catches up for real ([actsCatchUp]), the status
/// reads Updating for [catchUp].
///
/// The connection is cut in the two ways a device loses it: the network goes
/// (the monitor says so), or the network stays and the server answers nothing
/// ([silent]).
///
/// | | The device reports | The server | Status |
/// | --- | --- | --- | --- |
/// | no network | no network | (not asked) | waiting for network |
/// | [silent] | a network | answers nothing | connecting, probed with backoff |
///
/// [silent] is a network that is up but carries nothing (a captive portal,
/// mobile data run out): the link hears one request go unanswered as it turns
/// on, and every probe fails while it stays on. Turned off, the next probe
/// finds the server, as a real network coming back to life is found: no event
/// tells the app, only the probe.
///
/// At launch the link is up when the network is, with no acted catch-up.
final class ChatServerLink {
  /// The server's link on [monitor], up while the monitor has a network.
  ChatServerLink(
    ConnectionMonitor monitor, {
    this.actsCatchUp = true,
    this.handshake = const Duration(milliseconds: 700),
    this.catchUp = const Duration(milliseconds: 900),
    LinkProbePolicy policy = LinkProbePolicy.standard,
  }) : _monitor = monitor {
    // Before the link hears the monitor: a network that goes ends the
    // reconnect it interrupts first.
    monitor.addListener(_follow);
    link = TransportLink(
      monitor,
      reachable: monitor.network,
      policy: policy,
      probe: _probe,
    );
    silent.addListener(_followSilence);
  }

  final ConnectionMonitor _monitor;

  /// Whether a reconnect acts a catch-up of [catchUp]; false where the
  /// account's log catches up for real.
  final bool actsCatchUp;

  /// How long the link takes to come back: one probe's round trip.
  final Duration handshake;

  /// How long the acted catch-up after a reconnect runs.
  final Duration catchUp;

  /// The link itself.
  late final TransportLink link;

  /// Whether the server answers nothing while the device keeps its network.
  final foundation.ValueNotifier<bool> silent = foundation.ValueNotifier(false);

  /// Whether the server is reached: false with the network gone or the
  /// server silent, true again once a probe answers.
  late final foundation.ValueListenable<bool> reachable = ValueListenableBridge(
    link,
  );

  /// Whether a request gets through now, whatever the app believes of the
  /// link: the network is there and the server is not [silent]. True before
  /// [reachable] says so again, whose probe is what finds it out.
  bool get carries => _monitor.network && !silent.value;

  Timer? _$handshake;
  Completer<bool>? _$probe;
  Timer? _$catchUpTimer;
  ConnectionCatchUp? _$catchUp;
  bool _$disposed = false;

  void _follow() {
    if (!_monitor.network) _stopReconnect();
  }

  void _followSilence() {
    // Turning on stands for the first request that goes unanswered; turning
    // off tells the app nothing, the next probe finds the server.
    if (silent.value) link.unanswered();
  }

  // A round trip of [handshake], answered unless the network went meanwhile
  // or the server is silent. The catch-up begins before it answers: the link
  // up alone would read online for an instant, and the header would show
  // online between the two.
  Future<bool> _probe() {
    final probe = _$probe = Completer<bool>();
    _$handshake = Timer(handshake, () {
      _$handshake = null;
      _$probe = null;
      final answered = _monitor.network && !silent.value;
      if (answered && actsCatchUp) {
        _endCatchUp();
        _$catchUp = _monitor.beginCatchUp();
        _$catchUpTimer = Timer(catchUp, _endCatchUp);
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

  /// Takes the link out of the status. Idempotent. Before the monitor.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _monitor.removeListener(_follow);
    _stopReconnect();
    link.dispose();
    silent.dispose();
  }
}
