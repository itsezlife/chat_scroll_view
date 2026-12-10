import 'package:chat_ui/src/presence/status_line_switcher.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// A header's line that tells the connection's status in place of [child]
/// while the app is not online: "Waiting for network…", "Connecting…",
/// "Updating…" in the chrome strings ([ConnectionStrings]).
///
/// Put in place of a chat's subtitle, or of a chat list's title. [status]
/// is the shown status (`ShownConnectionStatus`, through a
/// `ValueListenableBridge`): its grace is applied before it gets here, so
/// the line switches as soon as the status does, by [motion] (the same
/// motion a chat's subtitle changes by, [StatusLineSwitcher]).
/// The status text is a live region, so assistive technology reads it as
/// it changes.
///
/// A host with its own header skin reads [status] itself and takes the
/// words from [labelOf].
class ConnectionStatusLine extends StatelessWidget {
  /// The line of [status], showing [child] while online.
  const ConnectionStatusLine({
    required this.status,
    required this.child,
    this.style,
    this.motion = StatusLineMotion.android,
    super.key,
  });

  /// The status shown.
  final ValueListenable<ConnectionStatus> status;

  /// What the line shows while online: the subtitle or title it stands in
  /// for.
  final Widget child;

  /// The status text's style over the chrome's base style
  /// ([ChromeTypography.of]); the child keeps its own.
  final TextStyle? style;

  /// How the line changes between the child and a status
  /// ([StatusLineMotion.android] by default: at once, its width easing).
  final StatusLineMotion motion;

  /// The words for [status] in [strings]; null for online.
  static String? labelOf(ConnectionStrings strings, ConnectionStatus status) =>
      switch (status) {
        ConnectionStatus.waitingForNetwork => strings.waitingForNetwork,
        ConnectionStatus.connecting => strings.connecting,
        ConnectionStatus.updating => strings.updating,
        ConnectionStatus.online => null,
      };

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.connectionOf(context);
    return ValueListenableBuilder<ConnectionStatus>(
      valueListenable: status,
      builder: (context, status, child) => StatusLineSwitcher(
        motion: motion,
        child: switch (labelOf(strings, status)) {
          final label? => Semantics(
            key: ValueKey(status),
            container: true,
            liveRegion: true,
            child: Text(
              label,
              style: ChromeTypography.of(context).merge(style),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          null => KeyedSubtree(key: const ValueKey(true), child: child!),
        },
      ),
      child: child,
    );
  }
}
