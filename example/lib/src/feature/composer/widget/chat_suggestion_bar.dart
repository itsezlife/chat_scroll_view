import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/mention_suggestions_controller.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/mention_suggestions_state.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/mention_token.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' hide RichText;

/// Receives what a picked suggestion puts in place of the query's token.
typedef ChatSuggestionPick =
    void Function(ComposerInputQuery query, RichText replacement);

/// The panel for the composer's `@` and `#` queries: a row of chips in its
/// header strip.
abstract final class ChatSuggestions {
  /// Key of the line that says the server is slow.
  static const ValueKey<String> slowKey = ValueKey('suggestions-slow');

  /// Key of the line that says the server did not answer, and asks it again.
  static const ValueKey<String> failedKey = ValueKey('suggestions-failed');

  /// The header for what [suggestions] hold now, or null when no panel is due.
  ///
  /// | | There is something to pick | There is nothing |
  /// | --- | --- | --- |
  /// | answered | chips | no panel |
  /// | asked | chips | no panel, then a line that it is slow |
  /// | failed | chips | a line that asks again when tapped |
  ///
  /// The panel is transient, so it takes the strip over a link preview or an
  /// edit while the token is open; they come back when it closes.
  static ComposerHeader? header(
    MentionSuggestionsController suggestions, {
    required ChatSuggestionPick onPick,
  }) {
    final state = suggestions.state;
    final MentionSuggestionsEntity(:query, :items, :isSlow) = state.data;
    if (query == null) return null;
    if (items.isNotEmpty) {
      return ComposerHeader.suggestion(
        builder: (context) => _ChipRow(
          items: items,
          onPick: (item) => onPick(query, item.replacement),
          onEnd: suggestions.loadMore,
        ),
      );
    }
    if (state.isFailed) {
      return ComposerHeader.suggestion(
        builder: (context) => _Line(
          key: failedKey,
          text: context.l10n.suggestionsFailed,
          onTap: suggestions.retry,
        ),
      );
    }
    if (!isSlow) return null;
    return ComposerHeader.suggestion(
      builder: (context) =>
          _Line(key: slowKey, text: context.l10n.suggestionsSlow),
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({
    required this.items,
    required this.onPick,
    required this.onEnd,
  });

  final List<MentionSuggestion> items;
  final ValueSetter<MentionSuggestion> onPick;

  /// The end of the row is near, or in sight.
  final VoidCallback onEnd;

  // How far before its end the row asks for more.
  static const double _ahead = 200;

  bool _follow(ScrollMetrics metrics) {
    if (metrics.extentAfter < _ahead) onEnd();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.composerOf(context);
    final style = ChromeTypography.of(context).copyWith(
      color: tokens.replyName,
      fontSize: 14,
      fontWeight: FontWeight.w500,
    );
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) => _follow(notification.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) => _follow(notification.metrics),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final item = items[index];
            // A tap that is not a focus change: the field keeps its caret, and
            // the keyboard stays up under the pick.
            return ChromeInk(
              color: tokens.replyName.withAlpha(0x24),
              hoverColor: tokens.replyName.withAlpha(0x12),
              borderRadius: BorderRadius.circular(6),
              onTap: () => onPick(item),
              child: Center(child: Text(item.label, maxLines: 1, style: style)),
            );
          },
        ),
      ),
    );
  }
}

/// One line in the place of the chips; tapped where [onTap] is given.
class _Line extends StatelessWidget {
  const _Line({required this.text, this.onTap, super.key});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.composerOf(context);
    final line = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ChromeTypography.of(
            context,
          ).copyWith(color: tokens.replyName, fontSize: 14),
        ),
      ),
    );
    if (onTap == null) return line;
    return ChromeInk(
      color: tokens.replyName.withAlpha(0x24),
      hoverColor: tokens.replyName.withAlpha(0x12),
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: line,
    );
  }
}
