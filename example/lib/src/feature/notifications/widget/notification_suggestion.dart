import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A row at the chat list's foot that asks for the notification permission
/// from a click (a browser ignores an ask no gesture started): shown while
/// [access] can still ask, gone once it is answered.
///
/// One ask at a time: taps while the browser's prompt is up do nothing.
class NotificationSuggestion extends StatefulWidget {
  /// The suggestion over [access].
  const NotificationSuggestion({required this.access, super.key});

  /// The permission it asks for.
  final NotificationAccessPort access;

  /// Key of the row, for a test to tap.
  static const ValueKey<String> rowKey = ValueKey<String>(
    'notification-suggestion',
  );

  /// The row's title.
  static const String title = 'Turn on notifications';

  /// The row's second line.
  static const String detail =
      'Get new messages while this tab is in the background';

  @override
  State<NotificationSuggestion> createState() => _NotificationSuggestionState();
}

class _NotificationSuggestionState extends State<NotificationSuggestion> {
  bool _askable = false;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final access = await widget.access.access();
    if (!mounted) return;
    setState(() => _askable = access == NotificationAccess.askable);
  }

  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    try {
      await widget.access.request();
    } finally {
      _asking = false;
    }
    await _read();
  }

  @override
  Widget build(BuildContext context) {
    if (!_askable) return const SizedBox.shrink();
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Semantics(
          button: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ChromeInk(
              key: NotificationSuggestion.rowKey,
              color: palette.onSurface.withAlpha(0x0F),
              onTap: () => unawaited(_ask()),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    ChromeIcon(
                      ChromeIconId.unmute,
                      size: 24,
                      color: palette.accent,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            NotificationSuggestion.title,
                            style: base.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: palette.onSurface,
                            ),
                          ),
                          Text(
                            NotificationSuggestion.detail,
                            style: base.copyWith(
                              fontSize: 13,
                              color: palette.onSurfaceMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
