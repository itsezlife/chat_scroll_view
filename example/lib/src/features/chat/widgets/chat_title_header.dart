import 'package:chat_ui/chat_ui.dart' show ConnectionStatusLine;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

/// The chat's title, with the connection's status under it while the app is
/// not online, where a chat header's subtitle is.
///
/// The demo's chat has no subtitle of its own (no presence, no member
/// count), so online the pill holds the title alone.
class ChatTitleHeader extends StatelessWidget {
  /// The header of the chat [title], telling [status].
  const ChatTitleHeader({required this.title, required this.status, super.key});

  /// The chat's name.
  final String title;

  /// The connection status shown (after the platform's grace).
  final ValueListenable<ConnectionStatus> status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = ChromeTypography.of(context).copyWith(color: scheme.onSurface);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.9),
        borderRadius: const BorderRadius.all(Radius.circular(20)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: base.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            ConnectionStatusLine(
              status: status,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              child: const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
