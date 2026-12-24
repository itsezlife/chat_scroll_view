import 'package:bulletins/bulletins.dart' show Bulletin;
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_bulletins.dart';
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

  /// The English texts.
  static const ChatDropStrings english = ChatDropStrings(
    notAFile: "This can't be sent as files",
    tooLarge: 'The file is too large to send',
    unreadable: "The file couldn't be read",
    emptyFolder: 'There are no files in the folder',
    notHere: "You can't send files to this chat",
    notIntoMessage: "This can't be put into a message",
    isSending: 'The message is already on its way',
  );

  /// The demo's Russian.
  static const ChatDropStrings russian = ChatDropStrings(
    notAFile: 'Это нельзя отправить файлами',
    tooLarge: 'Файл слишком большой для отправки',
    unreadable: 'Не удалось прочитать файл',
    emptyFolder: 'В папке нет файлов',
    notHere: 'В этот чат нельзя отправлять файлы',
    notIntoMessage: 'Это нельзя вставить в сообщение',
    isSending: 'Сообщение уже отправляется',
  );

  /// The set the demo shows.
  static const ChatDropStrings demo = russian;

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
