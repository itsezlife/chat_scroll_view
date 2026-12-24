/// Words of the attach confirm box's own controls; part of `AttachStrings`.
final class AttachBoxStrings {
  /// Strings with every member given.
  const AttachBoxStrings({
    required this.sendAsDocument,
    required this.renameFile,
    required this.renameTitle,
    required this.editCaption,
    required this.save,
    required this.editHint,
    required this.oneFile,
  });

  /// The checkbox that sends the one photo or video of the box as a file.
  final String sendAsDocument;

  /// The item menu's entry that names a file anew.
  final String renameFile;

  /// The title over the field the new name is typed in.
  final String renameTitle;

  /// The item menu's entry that writes a file's own caption, and the title
  /// over its field.
  final String editCaption;

  /// Keeps what was typed in either field, and an edited message.
  final String save;

  /// The line that says a click on the photo opens the editor.
  final String editHint;

  /// Said when several files are brought to an edited message, which takes one.
  final String oneFile;
}
