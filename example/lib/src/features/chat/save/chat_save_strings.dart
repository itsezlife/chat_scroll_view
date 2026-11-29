import 'package:chat_scroll_view_example/src/common/utils/russian_plural.dart';
import 'package:content_model/content_model.dart' show MediaItemKind;
import 'package:flutter/foundation.dart';
import 'package:mpx_library/mpx_library.dart'
    show SaveFailure, SaveResult$Failed;

/// The text of a save entry's row, as the platforms name their saves.
enum ChatSaveLabel {
  /// Android's picture save.
  saveToGallery,

  /// Android's save of a file or an animation.
  saveToDownloads,

  /// iOS's photo save.
  saveImage,

  /// iOS's video save.
  saveVideo,

  /// The GIF save of iOS and the desktops.
  saveGif,

  /// iOS's file save.
  saveToFiles,

  /// The desktops' photo save, which asks where.
  saveImageAs,

  /// The desktops' save of a video or a file, which asks where.
  saveAs,
}

/// Why a save failed, as the user is told: the saver's reason, with the
/// content that could not be reached told apart from the rest of
/// [SaveFailure.unavailable].
///
/// The generic [unavailable] is the last resort: a failure the others name
/// says what happened.
enum ChatSaveFailure {
  /// The user or a policy refused the access the save needs.
  accessDenied,

  /// The destination has no room.
  noSpace,

  /// The destination does not take this content.
  unsupportedFormat,

  /// The content was not on the device and its download failed.
  notDownloaded,

  /// The content is on no file the device can read any more (its local
  /// file was deleted, its source is gone).
  notFound,

  /// Any other failure.
  unavailable;

  /// The failure the user is told of [failed]: by its reason, and for an
  /// unavailable one by the saver's code (`download`, `noLease`).
  static ChatSaveFailure of(SaveResult$Failed failed) =>
      switch ((failed.reason, failed.code)) {
        (SaveFailure.accessDenied, _) => accessDenied,
        (SaveFailure.noSpace, _) => noSpace,
        (SaveFailure.unsupportedFormat, _) => unsupportedFormat,
        (SaveFailure.unavailable, 'download') => notDownloaded,
        (SaveFailure.unavailable, 'noLease') => notFound,
        (SaveFailure.unavailable, _) => unavailable,
      };
}

/// The words of saving: the save entries' rows, the progress dialog, the
/// "saved" bulletins per destination, kind and count, and a failure per
/// reason.
///
/// [english] holds the English texts; [russian] is the demo's language, as
/// `ChatBulletinStrings` is.
@immutable
final class ChatSaveStrings {
  /// A set of every text.
  const ChatSaveStrings({
    required this.label,
    required this.progressMessage,
    required this.cancel,
    required this.downloadsLink,
    required String Function(MediaItemKind? kind, int count) savedToGallery,
    required String Function(MediaItemKind? kind, int count) savedToDownloads,
    required this.failed,
  }) : _savedToGallery = savedToGallery,
       _savedToDownloads = savedToDownloads;

  /// The English texts.
  static const ChatSaveStrings english = ChatSaveStrings(
    label: _englishLabel,
    progressMessage: 'Loading…',
    cancel: 'Cancel',
    downloadsLink: 'Downloads',
    savedToGallery: _englishGallery,
    savedToDownloads: _englishDownloads,
    failed: _englishFailed,
  );

  /// The demo's Russian.
  static const ChatSaveStrings russian = ChatSaveStrings(
    label: _russianLabel,
    progressMessage: 'Загрузка…',
    cancel: 'Отмена',
    downloadsLink: 'Загрузки',
    savedToGallery: _russianGallery,
    savedToDownloads: _russianDownloads,
    failed: _russianFailed,
  );

  /// The set the demo shows: [russian], the language of its chrome strings.
  static const ChatSaveStrings demo = russian;

  /// A save entry's row text.
  final String Function(ChatSaveLabel label) label;

  /// The progress dialog's text.
  final String progressMessage;

  /// The progress dialog's cancel button.
  final String cancel;

  /// The word of [savedToDownloads] that opens the Downloads; every
  /// Downloads text holds it.
  final String downloadsLink;

  /// Why a save failed.
  final String Function(ChatSaveFailure failure) failed;

  final String Function(MediaItemKind? kind, int count) _savedToGallery;
  final String Function(MediaItemKind? kind, int count) _savedToDownloads;

  /// [count] items of [kind] saved to the gallery; a null [kind] for
  /// items of several kinds.
  String savedToGallery(MediaItemKind? kind, int count) =>
      _savedToGallery(kind, count);

  /// [count] items of [kind] saved to the Downloads; a null [kind] for
  /// items of several kinds. Holds [downloadsLink].
  String savedToDownloads(MediaItemKind? kind, int count) =>
      _savedToDownloads(kind, count);

  // --- English ---

  static String _englishLabel(ChatSaveLabel label) => switch (label) {
    ChatSaveLabel.saveToGallery => 'Save to Gallery',
    ChatSaveLabel.saveToDownloads => 'Save to Downloads',
    ChatSaveLabel.saveImage => 'Save Image',
    ChatSaveLabel.saveVideo => 'Save Video',
    ChatSaveLabel.saveGif => 'Save GIF',
    ChatSaveLabel.saveToFiles => 'Save to Files',
    ChatSaveLabel.saveImageAs => 'Save Image As…',
    ChatSaveLabel.saveAs => 'Save As',
  };

  static String _englishGallery(MediaItemKind? kind, int count) =>
      switch ((kind, count)) {
        (MediaItemKind.photo, 1) => 'Photo saved to gallery',
        (MediaItemKind.photo, _) => '$count photos saved to gallery',
        (MediaItemKind.video, 1) => 'Video saved to gallery',
        (MediaItemKind.video, _) => '$count videos saved to gallery',
        (MediaItemKind.animation, 1) => 'GIF saved to gallery',
        (MediaItemKind.animation, _) => '$count GIFs saved to gallery',
        (_, 1) => 'An item saved to gallery',
        _ => '$count items saved to gallery',
      };

  // Several items to the Downloads are files, whatever their kinds.
  static String _englishDownloads(MediaItemKind? kind, int count) =>
      switch ((kind, count)) {
        (MediaItemKind.photo, 1) => 'Photo saved to Downloads.',
        (MediaItemKind.video, 1) => 'Video saved to Downloads.',
        (MediaItemKind.animation, 1) => 'GIF saved to Downloads.',
        (_, 1) => 'File saved to Downloads.',
        _ => '$count files saved to Downloads.',
      };

  static String _englishFailed(ChatSaveFailure failure) => switch (failure) {
    ChatSaveFailure.accessDenied =>
      'The app needs storage access to save photos, videos and files. '
          'Allow it in Settings.',
    ChatSaveFailure.noSpace => 'Not enough space to save.',
    ChatSaveFailure.unsupportedFormat => "This file can't be saved there.",
    ChatSaveFailure.notDownloaded =>
      "Couldn't download the file. Check the connection and try again.",
    ChatSaveFailure.notFound => 'The file is no longer on this device.',
    ChatSaveFailure.unavailable => "Couldn't save. Try again later.",
  };

  // --- Russian ---

  static String _russianLabel(ChatSaveLabel label) => switch (label) {
    ChatSaveLabel.saveToGallery => 'Сохранить в галерею',
    ChatSaveLabel.saveToDownloads => 'Сохранить в загрузки',
    ChatSaveLabel.saveImage => 'Сохранить изображение',
    ChatSaveLabel.saveVideo => 'Сохранить видео',
    ChatSaveLabel.saveGif => 'Сохранить GIF',
    ChatSaveLabel.saveToFiles => 'Сохранить в Файлы',
    ChatSaveLabel.saveImageAs => 'Сохранить изображение как…',
    ChatSaveLabel.saveAs => 'Сохранить как…',
  };

  // The count leads after a colon, so the verb needs no agreement with it.
  static String _russianGallery(MediaItemKind? kind, int count) =>
      switch ((kind, count)) {
        (MediaItemKind.photo, 1) => 'Фото сохранено в галерею',
        (MediaItemKind.video, 1) => 'Видео сохранено в галерею',
        (MediaItemKind.animation, 1) => 'GIF сохранён в галерею',
        (MediaItemKind.photo, _) => 'Сохранено в галерею: $count фото',
        (MediaItemKind.video, _) => 'Сохранено в галерею: $count видео',
        (MediaItemKind.animation, _) => 'Сохранено в галерею: $count GIF',
        _ =>
          'Сохранено в галерею: $count '
              '${RussianPlural.wordOf(count, 'объект', 'объекта', 'объектов')}',
      };

  static String _russianDownloads(MediaItemKind? kind, int count) =>
      switch ((kind, count)) {
        (MediaItemKind.photo, 1) => 'Фото сохранено в Загрузки.',
        (MediaItemKind.video, 1) => 'Видео сохранено в Загрузки.',
        (MediaItemKind.animation, 1) => 'GIF сохранён в Загрузки.',
        (_, 1) => 'Файл сохранён в Загрузки.',
        _ =>
          'Сохранено в Загрузки: $count '
              '${RussianPlural.wordOf(count, 'файл', 'файла', 'файлов')}.',
      };

  static String _russianFailed(ChatSaveFailure failure) => switch (failure) {
    ChatSaveFailure.accessDenied =>
      'Приложению нужен доступ к хранилищу, чтобы сохранять фото, видео '
          'и файлы. Разрешите его в настройках.',
    ChatSaveFailure.noSpace => 'Недостаточно места для сохранения.',
    ChatSaveFailure.unsupportedFormat => 'Этот файл нельзя сохранить сюда.',
    ChatSaveFailure.notDownloaded =>
      'Не удалось загрузить файл. Проверьте подключение и попробуйте снова.',
    ChatSaveFailure.notFound => 'Файла больше нет на этом устройстве.',
    ChatSaveFailure.unavailable => 'Не удалось сохранить. Попробуйте позже.',
  };
}
