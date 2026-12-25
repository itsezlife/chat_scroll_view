import 'package:chat_scroll_view_example/src/backend/backend.dart'
    show ChatHistoryUnreachable;
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/widget/app_text_button.dart';
import 'package:flutter/material.dart';

/// Shown in a chat's place when it could not be read.
class ChatOpenFailedPage extends StatelessWidget {
  /// The page for [error], which [onRetry] tries past.
  const ChatOpenFailedPage({
    required this.error,
    required this.onRetry,
    this.hints,
    super.key,
  });

  /// What kept the chat from being read; never shown as it is.
  final Object error;

  /// Opens the chat again.
  final VoidCallback onRetry;

  /// What a developer reads of the failure; null in a shipped build.
  final Widget? hints;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.cloud_off, size: 64, color: theme.colorScheme.error),
                const SizedBox(height: 16),
                Text(
                  switch (error) {
                    ChatHistoryUnreachable() => l10n.backendUnavailable,
                    _ => l10n.chatOpenFailed,
                  },
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.chatOpenFailedHint,
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                if (hints case final hints?) ...[
                  const SizedBox(height: 8),
                  hints,
                ],
                const SizedBox(height: 24),
                AppTextButton.filled(
                  onPressed: onRetry,
                  icon: Icons.refresh,
                  label: l10n.actionRetry,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
