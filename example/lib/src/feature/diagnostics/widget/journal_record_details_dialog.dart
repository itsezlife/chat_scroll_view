import 'package:bulletins/bulletins.dart' show BulletinScope;
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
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
          barrierLabel: context.l10n.actionClose,
          builder: (_) => JournalRecordDetailsDialog(record: record),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
      confirm: l10n.actionCopy,
      cancel: l10n.actionClose,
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
          BulletinScope.of(context).show(ChatBulletins.notice(l10n.logCopied));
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
              label: l10n.logField('level'),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: JournalLevelBadge(level: record.level),
              ),
            ),
            _Field(
              label: l10n.logField('moment'),
              child: Text(record.time.journalDateTime, style: base),
            ),
            _Field(
              label: l10n.logField('source'),
              child: Text(record.source.name, style: base),
            ),
            if (!record.correlation.isEmpty)
              _Field(
                label: l10n.logField('ids'),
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
                label: l10n.logField('fields'),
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
                label: l10n.logField('error'),
                child: SelectableText(error, style: small),
              ),
            if (record.stackTrace case final trace?)
              _Field(
                label: l10n.logField('stackTrace'),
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
