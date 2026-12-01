/// Where the app's connection to its server stands, as the user is told it:
/// in the order a reconnect goes through them.
///
/// | Network | Every link reachable | A catch-up running | Status |
/// | --- | --- | --- | --- |
/// | no | any | any | [waitingForNetwork] |
/// | yes | no | any | [connecting] |
/// | yes | yes | yes | [updating] |
/// | yes | yes | no | [online] |
///
/// The device's network outranks the links (no link connects without it),
/// and a link down outranks a catch-up (nothing is caught up over a link
/// that is down).
enum ConnectionStatus {
  /// The device has no network.
  waitingForNetwork,

  /// The device has a network, and a link to the server is not up yet.
  connecting,

  /// Every link is up, and a source is catching up on what changed while
  /// it was down.
  updating,

  /// Every link is up and nothing is catching up.
  online;

  /// The status of these inputs, by the table above.
  factory ConnectionStatus.of({
    required bool network,
    required bool reachable,
    required bool catchingUp,
  }) => switch ((network, reachable, catchingUp)) {
    (false, _, _) => waitingForNetwork,
    (true, false, _) => connecting,
    (true, true, true) => updating,
    (true, true, false) => online,
  };

  /// Whether this is [online]: the status the user is not told about.
  bool get isOnline => this == online;
}
