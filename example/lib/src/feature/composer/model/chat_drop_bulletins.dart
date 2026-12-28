import 'package:bulletins/bulletins.dart' show Bulletin;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:mpx_library/mpx_library.dart' show DropRefusal;

/// What the chat and the chat list say when files dragged to them are
/// refused.
@immutable
final class ChatDropStrings {
  /// A set of every text.
  const ChatDropStrings({
    required this.notAFile,
    required this.tooLarge,
    required this.unreadable,
    required this.emptyFolder,
    required this.notHere,
    required this.notIntoMessage,
    required this.isSending,
  });

  /// The texts of [l10n]'s language.
  factory ChatDropStrings.of(AppLocalizations l10n) => ChatDropStrings(
    notAFile: l10n.dropRefusedNotAFile,
    tooLarge: l10n.dropRefusedTooLarge,
    unreadable: l10n.dropRefusedUnreadable,
    emptyFolder: l10n.dropRefusedEmptyFolder,
    notHere: l10n.dropRefusedNotHere,
    notIntoMessage: l10n.dropRefusedNotIntoMessage,
    isSending: l10n.dropRefusedIsSending,
  );

  /// A link or a text among the files, or things that do not go together.
  final String notAFile;

  /// A file over the limit.
  final String tooLarge;

  /// A file that is gone, or that its source never delivered.
  final String unreadable;

  /// A folder without files.
  final String emptyFolder;

  /// A chat the user may not send files to.
  final String notHere;

  /// Something an edited message cannot hold: a folder.
  final String notIntoMessage;

  /// Files for a send box that prepares its send.
  final String isSending;
}

/// The notice of a refused drop.
abstract final class ChatDropBulletins {
  /// Why something let go was not taken, in [strings]' words; [isEditing]
  /// while it was to go into an edited message.
  ///
  /// A box ([isBox]) refuses a place only while it prepares its send.
  static Bulletin refused(
    DropRefusal reason,
    ChatDropStrings strings, {
    bool isEditing = false,
    bool isBox = false,
  }) => ChatBulletins.error(switch (reason) {
    DropRefusal.notAFile => strings.notAFile,
    DropRefusal.tooLarge => strings.tooLarge,
    DropRefusal.unreadable => strings.unreadable,
    DropRefusal.emptyFolder => strings.emptyFolder,
    DropRefusal.notHere when isBox => strings.isSending,
    DropRefusal.notHere => isEditing ? strings.notIntoMessage : strings.notHere,
  });
}
