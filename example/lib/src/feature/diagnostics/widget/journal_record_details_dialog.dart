import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_export.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_record.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/widget/journal_record_row.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The whole of one record: level, time, source, operation, ids, fields,
/// error and stack. Copy puts the record on the clipboard as indented JSON.
class JournalRecordDetailsDialog extends StatelessWidget {
  /// The dialog of [record].
  const JournalRecordDetailsDialog({required this.record, super.key});

  /// The record shown.
  final JournalRecord record;

  /// Opens the dialog of [record] as a chrome alert on a box layer.
  static Future<void> show(BuildContext context, JournalRecord record) =>
      AppNavigator.open(
        context,
        () => ChromeAlert.open<void>(
          context,
          barrierLabel: 'Close',
          builder: (_) => JournalRecordDetailsDialog(record: record),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context).copyWith(
      color: palette.onSurface,
      // Selectable text asks for a baseline of a style that does not
      // inherit.
      textBaseline: TextBaseline.alphabetic,
    );
    final small = base.copyWith(
      fontSize: 12,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return ChromeAlert(
      title: '${record.category}.${record.op}',
      confirm: 'Copy',
      cancel: 'Close',
      destructive: false,
      onAnswer: (copy) async {
        if (!copy) {
          Navigator.of(context).pop();
          return;
        }
        await Clipboard.setData(
          ClipboardData(text: JournalExport.entryText(record)),
        );
        if (context.mounted) {
          ScaffoldMessenger.maybeOf(
            context,
          )?.showSnackBar(SnackBar(content: Text('Copied', style: base)));
        }
      },
      content: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            _Field(
              label: 'Level',
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: JournalLevelBadge(level: record.level),
              ),
            ),
            _Field(
              label: 'Time',
              child: Text(record.time.journalDateTime, style: base),
            ),
            _Field(
              label: 'Source',
              child: Text(record.source.name, style: base),
            ),
            if (!record.correlation.isEmpty)
              _Field(
                label: 'Ids',
                child: SelectableText(
                  [
                    for (final (name, id) in record.correlation.entries)
                      '$name: $id',
                  ].join('\n'),
                  style: small,
                ),
              ),
            if (record.fields.isNotEmpty)
              _Field(
                label: 'Fields',
                child: SelectableText(
                  [
                    for (final MapEntry(:key, :value) in record.fields.entries)
                      '$key: $value',
                  ].join('\n'),
                  style: small,
                ),
              ),
            if (record.error case final error?)
              _Field(
                label: 'Error',
                child: SelectableText(error, style: small),
              ),
            if (record.stackTrace case final trace?)
              _Field(
                label: 'Stack trace',
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: SelectableText(trace, style: small),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          label,
          style: ChromeTypography.of(context).copyWith(
            fontSize: 12,
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        child,
      ],
    );
  }
}
