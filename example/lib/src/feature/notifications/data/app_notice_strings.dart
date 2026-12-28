import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_ui/chat_ui.dart' show NotificationStringsWords;
import 'package:content_model/content_model.dart'
    show MessagePreviewKind, NoticeStrings;

/// The notifications' words outside the widget tree, in the app's language.
///
/// The platform's sink lives as long as the app, and the language may change
/// meanwhile: each word is read from the texts of the moment.
final class AppNoticeStrings implements NoticeStrings {
  /// The words of what [localizations] answers at each read.
  AppNoticeStrings(this._localizations);

  final AppLocalizations Function() _localizations;

  // The table is large: kept while the language stays.
  (String, NoticeStrings)? _$current;

  NoticeStrings get _words {
    final l10n = _localizations();
    if (_$current case (
      final locale,
      final words,
    ) when locale == l10n.localeName) {
      return words;
    }
    final words = NotificationStringsWords.of(ChromeStringsL10n.of(l10n));
    _$current = (l10n.localeName, words);
    return words;
  }

  @override
  String get newMessage => _words.newMessage;

  @override
  String get you => _words.you;

  @override
  String get reply => _words.reply;

  @override
  String get markAsRead => _words.markAsRead;

  @override
  String summary(int messages, int chats) => _words.summary(messages, chats);

  @override
  String previewWord(MessagePreviewKind kind, int count) =>
      _words.previewWord(kind, count);

  @override
  String veiledWord(MessagePreviewKind kind) => _words.veiledWord(kind);

  @override
  String spentWord(MessagePreviewKind kind) => _words.spentWord(kind);

  @override
  String senderInChat(String sender, String chat) =>
      _words.senderInChat(sender, chat);

  @override
  String senderLine(String sender, String text) =>
      _words.senderLine(sender, text);

  @override
  String get privateChats => _words.privateChats;

  @override
  String get groups => _words.groups;

  @override
  String get channels => _words.channels;

  @override
  String get inApp => _words.inApp;

  @override
  String get other => _words.other;
}
