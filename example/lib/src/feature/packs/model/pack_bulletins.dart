import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/pack_edits.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show PackSheetStrings;
import 'package:content_model/content_model.dart';
import 'package:panel_pages/panel_pages.dart';

/// What the feedback after a pack sheet's edits says: a title, and a line
/// under it.
typedef PackFeedback = ({String title, String info});

/// What the edits of the user's library say once done, as bulletins.
abstract final class PackBulletins {
  /// The bulletin after [applied], a favourite, recent or saved GIF edit,
  /// or null when [platform] (this app's when null) shows none: every one
  /// where it says library edits, and elsewhere only a full list that
  /// replaced its oldest where it says those.
  static Bulletin? ofLibraryEdit(
    AppliedEdit applied, {
    required LibraryLimits limits,
    required BulletinController? bulletins,
    required ChatBulletinStrings strings,
    AppPlatformPolicy? platform,
  }) {
    final policy = platform ?? AppPlatformPolicy.current();
    final shows =
        bulletins != null &&
        (policy.saysLibraryEdits ||
            (policy.saysListReplacements && applied.evicted != null));
    if (!shows) return null;
    return ChatBulletins.ofLibraryEdit(
      applied,
      limits: limits,
      strings: strings,
    );
  }

  /// The bulletin that says [edits], with Undo when they took packs away.
  ///
  /// A removal is held for as long as its bulletin shows Undo: the bulletin's
  /// commit on leave commits the edits (timed out, replaced by another,
  /// swiped away, the chat gone), and Undo takes them back.
  static Bulletin ofPackEdits(
    AppliedPackEdits edits,
    PackSheetStrings strings,
  ) {
    final feedback = feedbackOf(edits.requests, strings);
    final pack = edits.requests.first.pack;
    return Bulletin(
      title: feedback.title,
      message: feedback.info,
      leading: switch (pack.cover ?? pack.items.firstOrNull?.key) {
        final cover? => BulletinLeading.thumbnail(cover),
        null => null,
      },
      duration: edits.takesAway
          ? BulletinDuration.long
          : BulletinDuration.short,
      action: edits.takesAway
          ? BulletinAction.undo(onUndo: edits.undo, onCommit: edits.commit)
          : null,
    );
  }

  /// What the bulletin after [requests] says, in [strings]: its texts by kind
  /// and by what happened.
  static PackFeedback feedbackOf(
    List<PackEditRequest> requests,
    PackSheetStrings strings,
  ) {
    final (:edit, :pack) = requests.first;
    if (requests.length > 1) {
      final count = requests.length;
      return switch (edit) {
        LibraryEdit$InstallPack() => (
          title: strings.emojiAdded,
          info: strings.emojiPacksAddedInfo(count),
        ),
        _ => (
          title: strings.emojiRemoved,
          info: strings.emojiPacksRemovedInfo(count),
        ),
      };
    }
    final title = pack.title;
    return switch ((edit, pack.kind)) {
      (LibraryEdit$InstallPack(), PackKind.stickers) => (
        title: strings.stickersAdded,
        info: strings.stickersAddedInfo(title),
      ),
      (LibraryEdit$InstallPack(), PackKind.masks) => (
        title: strings.masksAdded,
        info: strings.masksAddedInfo(title),
      ),
      (LibraryEdit$InstallPack(), PackKind.emoji) => (
        title: strings.emojiAdded,
        info: strings.emojiAddedInfo(title),
      ),
      (LibraryEdit$ArchivePack(), PackKind.stickers) => (
        title: strings.stickersArchived,
        info: strings.stickersArchivedInfo(title),
      ),
      (LibraryEdit$ArchivePack(), PackKind.masks) => (
        title: strings.masksArchived,
        info: strings.masksArchivedInfo(title),
      ),
      (LibraryEdit$ArchivePack(), PackKind.emoji) => (
        title: strings.emojiArchived,
        info: strings.emojiArchivedInfo(title),
      ),
      (LibraryEdit$RemovePack(), PackKind.stickers) => (
        title: strings.stickersRemoved,
        info: strings.stickersRemovedInfo(title),
      ),
      (LibraryEdit$RemovePack(), PackKind.masks) => (
        title: strings.masksRemoved,
        info: strings.masksRemovedInfo(title),
      ),
      (LibraryEdit$RemovePack(), PackKind.emoji) => (
        title: strings.emojiRemoved,
        info: strings.emojiRemovedInfo(title),
      ),
    };
  }
}
