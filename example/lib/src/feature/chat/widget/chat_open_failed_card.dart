import 'package:chat_scroll_view_example/src/backend/backend.dart'
    show ChatHistoryUnreachable;
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/widget/app_text_button.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';

/// Shown where a chat's messages go when it could not be read: a card of the
/// chat's service colour over the wallpaper, under the header.
class ChatOpenFailedCard extends StatelessWidget {
  /// The card for [error], which [onRetry] tries past.
  const ChatOpenFailedCard({
    required this.error,
    required this.onRetry,
    this.hints,
    super.key,
  });

  /// The widest the card grows.
  static const double maxWidth = 320;

  /// What kept the chat from being read; never shown as it is.
  final Object error;

  /// Opens the chat again.
  final VoidCallback onRetry;

  /// What a developer reads of the failure; null in a shipped build.
  final Widget? hints;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pill = MessageTokensScope.of(context).servicePill;
    final base = ChromeTypography.of(context).copyWith(color: pill.text);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: pill.fill,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.cloud_off, size: 40, color: pill.text),
                const SizedBox(height: 12),
                Text(
                  switch (error) {
                    ChatHistoryUnreachable() => l10n.backendUnavailable,
                    _ => l10n.chatOpenFailed,
                  },
                  style: base.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.chatOpenFailedHint,
                  style: base.copyWith(fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                if (hints case final hints?) ...[
                  const SizedBox(height: 8),
                  DefaultTextStyle.merge(style: base, child: hints),
                ],
                const SizedBox(height: 12),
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
