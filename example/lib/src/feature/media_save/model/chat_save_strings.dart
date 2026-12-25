import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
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
  saveAs;

  /// The row's text in [l10n]'s language.
  String text(AppLocalizations l10n) => l10n.saveLabel(name);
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

/// The words of saving: the progress dialog, the "saved" bulletins per
/// destination, kind and count, and a failure per reason. A save entry's row
/// is worded by [ChatSaveLabel.text].
@immutable
final class ChatSaveStrings {
  /// A set of every text.
  const ChatSaveStrings({
    required this.progressMessage,
    required this.cancel,
    required this.downloadsLink,
    required String Function(MediaItemKind? kind, int count) savedToGallery,
    required String Function(MediaItemKind? kind, int count) savedToDownloads,
    required this.failed,
  }) : _savedToGallery = savedToGallery,
       _savedToDownloads = savedToDownloads;

  /// The texts of [l10n]'s language.
  factory ChatSaveStrings.of(AppLocalizations l10n) => ChatSaveStrings(
    progressMessage: l10n.saveProgress,
    cancel: l10n.saveCancel,
    downloadsLink: l10n.saveDownloadsLink,
    savedToGallery: (kind, count) => count == 1
        ? l10n.saveOneToGallery(_kindOf(kind))
        : l10n.saveManyToGallery(_kindOf(kind), count),
    // Several items to the Downloads are files, whatever their kinds.
    savedToDownloads: (kind, count) => count == 1
        ? l10n.saveOneToDownloads(_kindOf(kind))
        : l10n.saveManyToDownloads(count),
    failed: (failure) => l10n.saveFailed(failure.name),
  );

  // The kind as the texts tell it apart; any other falls to their `other`.
  static String _kindOf(MediaItemKind? kind) => switch (kind) {
    MediaItemKind.photo => 'photo',
    MediaItemKind.video => 'video',
    MediaItemKind.animation => 'animation',
    _ => 'other',
  };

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
}
