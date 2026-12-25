import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_dates.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:flutter/widgets.dart';

/// Day-separator pill for the demo chat.
///
/// One widget for both jobs: the inline divider above the first message of a
/// day, and the floating header pinned to the viewport top. The viewport fades
/// the inline copy out as it nears the floating one, so the two never collide
/// — the pill is free to carry its own padding.
class DateSeparator extends StatelessWidget {
  /// Builds the day pill for [date] — used inline and as the floating header.
  const DateSeparator({required this.date, super.key});

  /// A date within the day this separator labels.
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final tokens = MessageTokensScope.of(context).servicePill;
    return Center(
      child: Padding(
        padding: tokens.margin,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.fill,
            borderRadius: BorderRadius.circular(tokens.radius),
          ),
          child: Padding(
            padding: tokens.padding,
            child: Text(
              _formatDay(date, context.l10n),
              style: TextStyle(
                color: tokens.text,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Formats [date] as a day label: "Today" / "Yesterday" / "May 5" /
/// "May 5, 2024" (the year is shown only when it differs from the current
/// one).
///
/// Works in the local time zone — to match the default `groupBy`, which
/// also groups by the local calendar day. A timestamp parsed from ISO 8601 is
/// UTC; without this conversion the label could disagree with the grouping
/// near midnight — two distinct day groups printing the very same date.
String _formatDay(DateTime date, AppLocalizations l10n) {
  final local = date.toLocal();
  final now = DateTime.now();
  final day = DateTime(local.year, local.month, local.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return l10n.dayToday;
  if (diff == 1) return l10n.dayYesterday;
  final month = l10n.monthOfDay(L10nDates.monthOf(local));
  return local.year == today.year
      ? l10n.dayOfYear(local.day, month)
      : l10n.dayOfOtherYear(local.day, month, '${local.year}');
}
