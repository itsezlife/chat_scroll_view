import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chat_scroll_view_example/src/common/widget/app_sheet_row.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/link_activation.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/link_activation_labels.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The sheet of a link held in a message.
abstract final class LinkActionsSheet {
  /// Shows what a long press on a link offers: open it, or copy it.
  ///
  /// [onOpen] runs after the sheet closes; [onCopied] with the copied text.
  static Future<void> show(
    BuildContext context, {
    required String title,
    required String url,
    required VoidCallback onOpen,
    required ValueChanged<String> onCopied,
  }) {
    final activation = LinkActivation.fromUrl(url);
    return AppSheet.show<void>(
      context,
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        final text = ChromeTypography.of(
          context,
        ).copyWith(color: colors.onSurface);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title.isNotEmpty && title != url)
                    Text(
                      title,
                      style: text.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  Text(
                    url,
                    style: text.copyWith(color: colors.primary, fontSize: 13),
                  ),
                ],
              ),
            ),
            const Divider(),
            AppSheetRow(
              icon: switch (activation) {
                LinkActivation$Mention() ||
                LinkActivation$Username() => Icons.person_outline,
                LinkActivation$Hashtag() => Icons.tag,
                LinkActivation$Web() ||
                LinkActivation$Other() => Icons.open_in_browser,
              },
              label: activation.openLabel(context.l10n),
              onTap: () {
                Navigator.pop(context);
                onOpen();
              },
            ),
            AppSheetRow(
              icon: Icons.copy,
              label: activation.copyLabel(context.l10n),
              onTap: () {
                Navigator.pop(context);
                Clipboard.setData(ClipboardData(text: url));
                onCopied(url);
              },
            ),
          ],
        );
      },
    );
  }
}
