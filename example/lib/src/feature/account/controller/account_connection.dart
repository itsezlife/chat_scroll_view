import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:mpx/mpx.dart' show NetworkClass;

/// The account's connection status: the device's network feeds the
/// [monitor], each server's link opens itself on it, and [shown] is what a
/// header says of it.
///
/// Which server is behind it is not known here: the backend's link and its
/// live feed ([followLink]) say when it is reached.
final class AccountConnection {
  /// Follows [network] and shows the status through [grace].
  AccountConnection({
    required foundation.ValueListenable<NetworkClass> network,
    required ConnectionGrace grace,
  }) : _network = network,
       monitor = ConnectionMonitor(
         network: network.value != NetworkClass.none,
       ) {
    shown = ShownConnectionStatus(monitor, grace: grace);
    network.addListener(_follow);
  }

  final foundation.ValueListenable<NetworkClass> _network;

  /// The status as it is; a server opens its link here.
  final ConnectionMonitor monitor;

  /// The status through the platform's grace: what a header shows.
  late final ShownConnectionStatus shown;

  /// [shown] as a foundation listenable, for the header's line.
  foundation.ValueListenable<ConnectionStatus> get status =>
      ValueListenableBridge(shown);

  void _follow() =>
      monitor.networkChanged(online: _network.value != NetworkClass.none);

  /// Opens a link on [monitor] that is up while [reachable] is true (a
  /// server's live feed); the returned function closes it.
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

  /// Stops following and releases the status; the links on it first.
  void dispose() {
    _network.removeListener(_follow);
    shown.dispose();
    monitor.dispose();
  }
}
