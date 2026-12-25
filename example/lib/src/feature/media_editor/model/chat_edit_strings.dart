import 'package:chat_capabilities/chat_capabilities.dart' show MediaKind;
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

  /// The demo's Russian, the language of its chrome strings.
  static const ChatEditStrings demo = ChatEditStrings(
    addMedia: 'Добавить медиа',
    addMediaHint: 'Нажмите, чтобы добавить медиа',
    edit: _edit,
    editHint: _editHint,
    replace: _replace,
    sendAsNew: 'Отправить как новое',
    messageGone: 'Сообщение удалено',
    captionTooLong: _captionTooLong,
    notReplaced: 'Не удалось изменить сообщение',
    onlyOneFile: 'В сообщение можно вставить только один файл',
    notSent: 'Не удалось отправить сообщение',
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

  static String _noun(MediaKind kind) => switch (kind) {
    MediaKind.photo => 'фото',
    MediaKind.video => 'видео',
    MediaKind.animation => 'GIF',
    MediaKind.audio => 'аудио',
    _ => 'файл',
  };

  static String _edit(MediaKind kind) => 'Изменить ${_noun(kind)}';

  static String _editHint(MediaKind kind) =>
      'Нажмите, чтобы изменить ${_noun(kind)}';

  static String _replace(MediaKind kind) => 'Заменить ${_noun(kind)}';

  static String _captionTooLong(int over) => 'Подпись длиннее на $over';
}
