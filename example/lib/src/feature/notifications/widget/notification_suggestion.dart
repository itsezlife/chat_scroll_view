import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_controller.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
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

  @override
  State<NotificationSuggestion> createState() => _NotificationSuggestionState();
}

class _NotificationSuggestionState extends State<NotificationSuggestion> {
  late final NotificationAccessController _access =
      NotificationAccessController(widget.access);
  late final ValueListenable<bool> _askable = _access.select(
    (state) => state.isAskable,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_access.read());
  }

  @override
  void dispose() {
    _access.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _askable,
    builder: (context, askable, _) =>
        askable ? _row(context) : const SizedBox.shrink(),
  );

  Widget _row(BuildContext context) {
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
              onTap: () => unawaited(_access.ask()),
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
                            context.l10n.notifySuggestionTitle,
                            style: base.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: palette.onSurface,
                            ),
                          ),
                          Text(
                            context.l10n.notifySuggestionDetail,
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
