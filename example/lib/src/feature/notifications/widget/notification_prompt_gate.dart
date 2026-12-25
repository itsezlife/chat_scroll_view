import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_prompt.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The first screen, which runs [prompt] once it shows: the system's
/// notification prompt, and after a refusal the explanation as a chrome
/// alert ("Continue" asks again, "Open settings" once the system no longer
/// asks). Without a prompt it is [child] alone.
class NotificationPromptGate extends StatefulWidget {
  /// [child], running [prompt] after its first frame.
  const NotificationPromptGate({
    required this.prompt,
    required this.child,
    super.key,
  });

  /// The prompt to run; null where there is no envelope to ask for.
  final NotificationPrompt? prompt;

  /// The screen.
  final Widget child;

  @override
  State<NotificationPromptGate> createState() => _NotificationPromptGateState();
}

class _NotificationPromptGateState extends State<NotificationPromptGate> {
  @override
  void initState() {
    super.initState();
    final prompt = widget.prompt;
    if (prompt == null) return;
    // After the first frame: the prompt covers a screen that shows.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(prompt.run(explain: _explain));
    });
  }

  // Null when the user never saw it: the screen went, or it has something
  // of its own open that the alert would come up over.
  Future<bool?> _explain(NotificationAccess access) async {
    if (!mounted) return null;
    final l10n = context.l10n;
    return AppNavigator.open(context, () async {
      final confirmed = await ChromeAlert.show(
        context,
        title: l10n.notificationPromptTitle,
        message: l10n.notificationPromptMessage,
        confirm: access == NotificationAccess.blocked
            ? l10n.notificationPromptSettings
            : l10n.notificationPromptProceed,
        cancel: l10n.notificationPromptLater,
        destructive: false,
      );
      return confirmed ?? false;
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
