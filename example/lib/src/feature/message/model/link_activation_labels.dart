import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/link_activation.dart';

/// What the chat says about an activated link.
extension LinkActivationLabels on LinkActivation {
  // The message key's case, and what the link points at.
  (String, String) get _said => switch (this) {
    LinkActivation$Web(:final uri) => ('web', '$uri'),
    LinkActivation$Mention(:final id) => ('mention', id),
    LinkActivation$Username(:final name) => ('username', name),
    LinkActivation$Hashtag(:final tag) => ('hashtag', tag),
    LinkActivation$Other(:final url) => ('other', url),
  };

  /// The row that opens the link.
  String openLabel(AppLocalizations l10n) => l10n.linkOpen(_said.$1);

  /// The row that copies the link.
  String copyLabel(AppLocalizations l10n) => l10n.linkCopy(_said.$1);

  /// The notice of a tapped link.
  String notice(AppLocalizations l10n) {
    final (kind, target) = _said;
    return l10n.linkNotice(kind, target);
  }
}
