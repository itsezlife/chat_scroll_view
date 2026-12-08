import 'package:content_model/src/connection/connection_status.dart';
import 'package:listen/listen.dart';

/// The app's [ConnectionStatus], from what the host feeds it: the device's
/// network ([networkChanged]), each link to a server it uses ([openLink])
/// and each catch-up a source runs after a reconnect ([beginCatchUp]).
///
/// The status is the table of [ConnectionStatus.of] over those inputs,
/// right away: no grace. What a header shows goes through a
/// `ShownConnectionStatus`, which adds the platform's grace.
///
/// One monitor serves the app, not a chat: a chat opened while the network
/// is down reads the status it already has. A link is any connection the
/// app needs now (a realtime channel, an in-process server's reachability);
/// with none open the network alone decides. A feeder reports its link down
/// when its connection drops and up once it is back; the monitor does not
/// guess a link's state from the network. A `TransportLink` is such a
/// feeder for a server reached by requests: it reads the link from the
/// requests' own answers and probes while they go unanswered. A source that catches up after
/// its link comes back begins the catch-up before it reports the link up:
/// the other way round, the status reads online for an instant between.
///
/// Notifies once per change of [value]. After [dispose] it is silent and
/// every command, its links' and catch-ups' included, does nothing.
final class ConnectionMonitor
    with ChangeNotifier
    implements ValueListenable<ConnectionStatus> {
  /// A monitor with no link and no catch-up, the device's network [network]
  /// (online when true).
  ConnectionMonitor({bool network = true}) : _$network = network {
    _$value = _compute();
  }

  bool _$network;
  final Set<ConnectionLink> _$links = {};
  int _$catchUps = 0;
  late ConnectionStatus _$value;
  bool _$disposed = false;

  @override
  ConnectionStatus get value => _$value;

  /// Whether the device reports a network, as last fed to [networkChanged].
  ///
  /// Every change of it changes [value] (to or from
  /// [ConnectionStatus.waitingForNetwork]), so a listener hears it.
  bool get network => _$network;

  /// The device's network came ([online] true) or went.
  void networkChanged({required bool online}) {
    if (_$disposed || _$network == online) return;
    _$network = online;
    _update();
  }

  /// A link the status waits for until it reports [ConnectionLink.reachable]:
  /// unreachable unless [reachable] says otherwise.
  ConnectionLink openLink({bool reachable = false}) {
    final link = ConnectionLink._(this, reachable: reachable);
    if (_$disposed) return link.._$closed = true;
    _$links.add(link);
    _update();
    return link;
  }

  /// A source began catching up; the status reads [ConnectionStatus.updating]
  /// (while every link is up) until each catch-up begun has ended.
  ConnectionCatchUp beginCatchUp() {
    final catchUp = ConnectionCatchUp._(this);
    if (_$disposed) return catchUp.._$ended = true;
    _$catchUps++;
    _update();
    return catchUp;
  }

  ConnectionStatus _compute() => ConnectionStatus.of(
    network: _$network,
    reachable: _$links.every((link) => link.reachable),
    catchingUp: _$catchUps > 0,
  );

  void _update() {
    if (_$disposed) return;
    final next = _compute();
    if (next == _$value) return;
    _$value = next;
    notifyListeners();
  }

  void _closeLink(ConnectionLink link) {
    if (_$links.remove(link)) _update();
  }

  void _endCatchUp() {
    if (_$disposed) return;
    _$catchUps--;
    _update();
  }

  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$links.clear();
    super.dispose();
  }
}

/// One connection the [ConnectionMonitor] waits for: its feeder sets
/// [reachable] as the connection drops and comes back, and [close]s it
/// when the app no longer uses it.
final class ConnectionLink {
  ConnectionLink._(this._monitor, {required bool reachable})
    : _$reachable = reachable;

  final ConnectionMonitor _monitor;
  bool _$reachable;
  bool _$closed = false;

  /// Whether the connection is up.
  bool get reachable => _$reachable;

  set reachable(bool reachable) {
    if (_$closed || _$reachable == reachable) return;
    _$reachable = reachable;
    _monitor._update();
  }

  /// Takes the link out of the status. Idempotent.
  void close() {
    if (_$closed) return;
    _$closed = true;
    _monitor._closeLink(this);
  }
}

/// One catch-up a source runs; [end] it when the source has caught up or
/// gave up.
final class ConnectionCatchUp {
  ConnectionCatchUp._(this._monitor);

  final ConnectionMonitor _monitor;
  bool _$ended = false;

  /// Ends the catch-up. Idempotent.
  void end() {
    if (_$ended) return;
    _$ended = true;
    _monitor._endCatchUp();
  }
}
