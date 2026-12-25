import 'package:chat_capabilities/chat_capabilities.dart' show MediaKind;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:meta/meta.dart';

/// The words of a sent message's media while it is edited: the bar's buttons,
/// the editor's second way out, and what the user is told.
@immutable
final class ChatEditStrings {
  /// A set of every text.
  const ChatEditStrings({
    required this.addMedia,
    required this.addMediaHint,
    required this.edit,
    required this.editHint,
    required this.replace,
    required this.sendAsNew,
    required this.messageGone,
    required this.captionTooLong,
    required this.notReplaced,
    required this.onlyOneFile,
    required this.notSent,
  });

  /// The texts of [l10n]'s language.
  factory ChatEditStrings.of(AppLocalizations l10n) => ChatEditStrings(
    addMedia: l10n.messageEditAddMedia,
    addMediaHint: l10n.messageEditAddMediaHint,
    edit: (kind) => l10n.messageEditMedia(kind.name),
    editHint: (kind) => l10n.messageEditMediaHint(kind.name),
    replace: (kind) => l10n.messageEditReplace(kind.name),
    sendAsNew: l10n.messageEditSendAsNew,
    messageGone: l10n.messageEditGone,
    captionTooLong: l10n.attachCaptionOver,
    notReplaced: l10n.messageEditNotReplaced,
    onlyOneFile: l10n.messageEditOnlyOneFile,
    notSent: l10n.messageEditNotSent,
  );

  /// The button that brings a text its first media.
  final String addMedia;

  /// What a tap on the bar of a text does.
  final String addMediaHint;

  /// The button that opens a message's own media in the editor, by its kind.
  final String Function(MediaKind kind) edit;

  /// What a tap on the bar of such a message does.
  final String Function(MediaKind kind) editHint;

  /// The button that brings another file in the place of a kind.
  final String Function(MediaKind kind) replace;

  /// The editor's button beside Done.
  final String sendAsNew;

  /// The message went while its media was edited.
  final String messageGone;

  /// The text is longer than a caption may be, by a number of characters.
  final String Function(int over) captionTooLong;

  /// The message did not take the media.
  final String notReplaced;

  /// Several files were brought to an edit, which takes one.
  final String onlyOneFile;

  /// A new message could not be made of what was edited.
  final String notSent;
}
