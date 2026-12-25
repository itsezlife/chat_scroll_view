import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatPreImeBackClaim;
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/pack_edits.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/pack_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/widget/chat_confirm_box.dart';
import 'package:chat_scroll_view_example/src/feature/packs/widget/chat_sheet_bulletins.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:panel_pages/panel_pages.dart';

/// How this host shows a pack sheet and answers it: the library edit, the
/// bulletin after it, and what the sheet picks.
///
/// The sheet asks; the host applies each edit to [PackContent.library] and
/// shows one bulletin for the button's edits, with Undo when they took packs
/// away. A bulletin raised while the sheet is up shows over the sheet, above
/// its bottom bar ([ChatSheetBulletins]); one raised as it closes (the
/// button's) on the chat, through the chat's `BulletinController`. The bulletin's layout: the pack's
/// cover leads it, a removal or an archiving
/// stays [BulletinDuration.long] (2750 ms) and an addition
/// [BulletinDuration.short] (1500 ms).
abstract final class ChatPackSheets {
  /// The box that asks before [requests] take packs away, naming their
  /// packs by title.
  static ChatConfirmBox confirmBoxOf(
    List<PackEditRequest> requests, {
    required ChatConfirmStrings strings,
  }) => ChatConfirmBox(
    question: strings.removePack(
      requests.map((request) => request.pack.title).join(', '),
    ),
    confirm: strings.removeAction,
    cancel: strings.cancelAction,
  );

  /// Opens the sheet of [pack], of [kind], over [context]; [onPick] (null when
  /// nothing can be sent or inserted here) takes what the sheet picks, and
  /// [onCopy] what an emoji sheet's preview copies. An
  /// emoji sheet opened from a custom emoji in a message shows that emoji,
  /// [previewEmoji], above it.
  static Future<void> open(
    BuildContext context, {
    required PackContent content,
    required BulletinController? bulletins,
    required PackId pack,
    required PackKind kind,
    ValueChanged<ContentDescriptor>? onPick,
    ValueChanged<ContentDescriptor>? onCopy,
    AppPlatformPolicy? platform,
    ContentKey? previewEmoji,
  }) => _show(
    context,
    content: content,
    bulletins: bulletins,
    packs: [pack],
    kind: kind,
    onPick: onPick,
    onCopy: onCopy,
    platform: platform ?? AppPlatformPolicy.current(),
    previewEmoji: previewEmoji,
  );

  /// Opens one emoji sheet of [packs] (each once, in order) over [context]:
  /// the packs of a message's custom emoji. [onPick] takes an emoji the sheet
  /// inserts, and [onCopy] one its preview copies.
  static Future<void> openEmojiPacks(
    BuildContext context, {
    required PackContent content,
    required BulletinController? bulletins,
    required List<PackId> packs,
    ValueChanged<ContentDescriptor>? onPick,
    ValueChanged<ContentDescriptor>? onCopy,
    AppPlatformPolicy? platform,
  }) => _show(
    context,
    content: content,
    bulletins: bulletins,
    packs: packs,
    kind: PackKind.emoji,
    onPick: onPick,
    onCopy: onCopy,
    platform: platform ?? AppPlatformPolicy.current(),
  );

  static Future<void> _show(
    BuildContext context, {
    required PackContent content,
    required BulletinController? bulletins,
    required List<PackId> packs,
    required PackKind kind,
    required ValueChanged<ContentDescriptor>? onPick,
    required AppPlatformPolicy platform,
    ValueChanged<ContentDescriptor>? onCopy,
    ContentKey? previewEmoji,
  }) {
    final l10n = context.l10n;
    // A bulletin raised while the sheet is up shows over it, above its
    // bottom bar; one raised as it closes (the button's edit) on the screen.
    final sheetBulletins = ChatSheetBulletins(bulletins);
    // Favourites from the sheet's preview: at once, as from the panel's, and
    // shown at once by the panel under the sheet, with their bulletin.
    void libraryEdit(LibraryEdit edit) {
      final applied = content.libraryShown.apply(edit);
      final target = sheetBulletins.target;
      if (PackBulletins.ofLibraryEdit(
            applied,
            limits: content.library.limits,
            bulletins: target,
            strings: ChatBulletinStrings.of(l10n),
            platform: platform,
          )
          case final bulletin?) {
        target?.show(bulletin);
      }
    }

    final strings = ChromeStringsScope.packSheetOf(context);
    BuildContext? sheetContext;
    // Under a pointer a removal asks first, in a box that takes the pack
    // box's place on its layer. Cancelled, the pack box comes back;
    // confirmed, the layer closes with both and the pack is removed.
    void edits(List<PackEditRequest> requests) {
      final sheet = sheetContext;
      if (platform.confirmsPackRemovals &&
          PackEdits.takesAway(requests) &&
          sheet != null &&
          sheet.mounted) {
        ChromeBoxLayer.of(sheet)
            .show<bool>(
              (_) =>
                  confirmBoxOf(requests, strings: ChatConfirmStrings.of(l10n)),
            )
            .then((confirmed) {
              if (confirmed ?? false) {
                apply(
                  content.library,
                  requests,
                  strings,
                  sheetBulletins.target,
                  platform: platform,
                );
              }
            })
            .ignore();
        return;
      }
      apply(
        content.library,
        requests,
        strings,
        sheetBulletins.target,
        platform: platform,
      );
    }

    // A pack that cannot be found is said in an error bulletin, on the screen
    // the sheet closes back to.
    void unavailable(PackLookup _) => bulletins?.show(
      ChatBulletins.error(
        kind == PackKind.emoji
            ? strings.emojiNotFound
            : strings.stickersNotFound,
      ),
    );
    final picked = switch (onPick) {
      final pick? => (PackSheetItem item) => pick(item.item),
      null => null,
    };
    // Back closes the sheet first (with its own reverse animation): its claim
    // stacks over the panel's and is taken before a raised keyboard.
    final backClaim = ChatPreImeBackClaim.push(() async {
      if (content.previews.dismiss()) return true;
      if (sheetContext case final sheet? when sheet.mounted) {
        unawaited(Navigator.maybePop(sheet));
      }
      return true;
    });
    return PackSheet.show(
      context,
      arrangement: platform.packSheetArrangement,
      layer: sheetBulletins.layer,
      builder: (sheet) {
        sheetContext = sheet;
        return switch (kind) {
          PackKind.emoji => EmojiPackSheet(
            packIds: packs,
            packs: content.source,
            library: content.library,
            assets: content.assets,
            onEditsRequested: edits,
            onPick: picked,
            onUnavailable: unavailable,
            previewEmoji: previewEmoji,
            previews: content.previews,
            onCopyRequested: switch (onCopy) {
              final copy? => (item) => copy(item.item),
              null => null,
            },
          ),
          PackKind.stickers || PackKind.masks => StickerPackSheet(
            pack: packs.single,
            packs: content.source,
            library: content.library,
            assets: content.assets,
            onEditsRequested: edits,
            onPick: picked,
            onUnavailable: unavailable,
            previews: content.previews,
            onLibraryEditRequested: libraryEdit,
          ),
        };
      },
    ).whenComplete(backClaim.pop);
  }

  /// Applies [requests] to [library] and shows their bulletin through
  /// [bulletins], with Undo for a removal or an archiving.
  ///
  /// With no [bulletins], or where [platform] (this app's when null) says no
  /// library edits, there is no Undo, and the edits are done at once.
  static void apply(
    ContentLibrary library,
    List<PackEditRequest> requests,
    PackSheetStrings strings,
    BulletinController? bulletins, {
    AppPlatformPolicy? platform,
  }) {
    if (requests.isEmpty) return;
    final says = (platform ?? AppPlatformPolicy.current()).saysLibraryEdits;
    final edits = PackEdits.apply(
      library,
      requests,
      undoable: says && bulletins != null,
    );
    if (says) bulletins?.show(PackBulletins.ofPackEdits(edits, strings));
  }
}
