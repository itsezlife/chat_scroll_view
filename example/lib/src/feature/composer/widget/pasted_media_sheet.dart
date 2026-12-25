import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chat_scroll_view_example/src/common/widget/app_text_button.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show PastedMedia, PastedMedia$Bytes, PastedMedia$File;
import 'package:flutter/material.dart';

/// The sheet of media pasted into the composer, before it is sent.
abstract final class PastedMediaSheet {
  /// Shows what a paste of media would send: each image, each file by name.
  /// Completes with whether the user chose to send. The app sends no pasted
  /// media yet, so the caller only reports the choice.
  static Future<bool> show(
    BuildContext context,
    List<PastedMedia> media,
  ) async {
    final send = await AppSheet.show<bool>(
      context,
      builder: (context) {
        final l10n = context.l10n;
        final text = ChromeTypography.of(
          context,
        ).copyWith(color: Theme.of(context).colorScheme.onSurface);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                l10n.pastedMediaTitle(media.length),
                style: text.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: media.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) => _PastedMediaTile(media[index]),
              ),
            ),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              children: <Widget>[
                AppTextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  label: l10n.actionCancel,
                ),
                AppTextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  label: l10n.actionSend,
                ),
              ],
            ),
          ],
        );
      },
    );
    return send ?? false;
  }
}

class _PastedMediaTile extends StatelessWidget {
  const _PastedMediaTile(this.media);

  final PastedMedia media;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: SizedBox.square(
      dimension: 120,
      child: switch (media) {
        PastedMedia$Bytes(:final bytes, :final mimeType)
            when mimeType.startsWith('image/') =>
          Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (context, _, _) =>
                _FileTile(context.l10n.pastedMediaImage),
          ),
        PastedMedia$Bytes(:final name, :final mimeType) => _FileTile(
          name ?? mimeType,
        ),
        PastedMedia$File(:final path) => _FileTile(
          path.split(RegExp(r'[/\\]')).last,
        ),
      },
    ),
  );
}

class _FileTile extends StatelessWidget {
  const _FileTile(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Icon(Icons.insert_drive_file_outlined),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
