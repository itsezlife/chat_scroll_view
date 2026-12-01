/// Strings of the connection status a header shows in place of its title
/// or subtitle while the app is not online.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation. Each is the whole line, its trailing ellipsis included.
final class ConnectionStrings {
  /// Connection strings with every member given.
  const ConnectionStrings({
    required this.waitingForNetwork,
    required this.connecting,
    required this.updating,
  });

  /// The device has no network.
  final String waitingForNetwork;

  /// A connection to the server is being made.
  final String connecting;

  /// The app is catching up on what changed while it was away.
  final String updating;
}
